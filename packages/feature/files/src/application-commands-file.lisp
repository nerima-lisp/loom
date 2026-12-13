(in-package #:loom/feature/files)

(eval-when (:load-toplevel :execute)
  (loom/core/editor-session:register-mode-line-segment
   :file-format 30 (function %mode-line-file-format) :feature/files))

(defun %file-buffer-name (path)
  "Return a unique display name for PATH among the session buffers."
  (let* ((filename (native-path-basename path))
         (existing (loom/feature/buffers:find-buffer-by-name *editor-session* filename)))
    (if existing
        (let ((directory (or (car (last (pathname-directory path))) "root")))
          (loop for suffix from 1
                for name = (if (= suffix 1)
                               (format nil "~A<~A>" filename directory)
                               (format nil "~A<~A-~D>" filename directory suffix))
                unless (loom/feature/buffers:find-buffer-by-name *editor-session* name)
                  return name))
        filename)))

(defun %make-file-buffer (path &key name initial-content)
  "Create a buffer for PATH and infer its major mode from the path."
  (let ((buffer
         (make-buffer :name
                      (or name (%file-buffer-name path))
                      :path
                      path
                      :initial-content
                      initial-content)))
    (%remember-file-snapshot buffer nil)
    (buffer-set-major-mode buffer (loom/feature/mode:major-mode-for-path path))
    buffer))

(defun make-file-buffer (path &key name initial-content)
  "Create a buffer for PATH and infer its major mode from the path."
  (%make-file-buffer path :name name :initial-content initial-content))

(defvar *recent-file-recorder*
  nil)

(defun register-recent-file-recorder (owner function)
  "Register OWNER's callback for recording paths visited or written by this
feature.

FUNCTION receives a path. Registering again as OWNER replaces its callback; a
different owner is rejected."
  (unless (functionp function)
    (error "Recent-file recorder must be a function"))
  (when
      (and *recent-file-recorder*
           (not (equal (car *recent-file-recorder*) owner)))
    (error "Recent-file recorder is already registered by ~S"
           (car *recent-file-recorder*)))
  (setf *recent-file-recorder* (cons owner function))
  function)

(defun %record-recent-file (path)
  (unless *recent-file-recorder*
    (error "Recent-file recorder is not registered"))
  (funcall (cdr *recent-file-recorder*) path))

(progn
  (defvar *find-file-candidate-cache* nil)

  (defun %find-file-directory-candidates (directory-text resolved-directory)
    (let* ((stamp
             (and *file-metadata-stamp-reader*
                  (funcall *file-metadata-stamp-reader* resolved-directory)))
           (cache *find-file-candidate-cache*)
           (cache-hit-p
             (and stamp
                  cache
                  (string= directory-text (first cache))
                  (equal stamp (second cache)))))
      (if cache-hit-p
          (third cache)
          (let ((entries nil))
            (host-kit:call-with-directory-entries
             (lambda (child-path metadata)
               (let* ((kind (host-kit:file-metadata-kind metadata))
                      (name (native-path-basename child-path)))
                 (when (member kind '(:directory :regular-file))
                   (push (cons (concatenate 'string
                                            directory-text
                                            name
                                            (if (eq kind :directory) "/" ""))
                               kind)
                         entries))))
             resolved-directory)
            (setf entries
                  (mapcar #'car
                          (sort entries
                                (lambda (first second)
                                  (or (and (eq (cdr first) :directory)
                                           (eq (cdr second) :regular-file))
                                      (and (eq (cdr first) (cdr second))
                                           (string< (car first)
                                                    (car second))))))))
            (when stamp
              (setf *find-file-candidate-cache*
                    (list directory-text stamp entries)))
            entries)))))

(defun %find-file-candidates (input)
  "Return path candidates from INPUT's existing parent directory."
  (let* ((separator (position #\/ input :from-end t))
         (directory-text (if separator (subseq input 0 (1+ separator)) ""))
         (directory (if (string= directory-text "")
                        #p"./"
                        (pathname directory-text)))
         (resolved-directory (probe-file directory)))
    (when (and resolved-directory
               (host-kit:directory-pathname-p resolved-directory))
      (%find-file-directory-candidates directory-text resolved-directory))))
(defun %recent-file-candidates (input)
  "Return recent file paths suitable for minibuffer completion."
  (declare (ignore input))
  (copy-list (editor-state-recent-files *editor-state*)))

(defun %show-buffer-in-selected-window (buffer &optional on-display)
  "Register BUFFER and display it in the selected window."
  (register-buffer *editor-session* buffer)
  (let ((window
          (loom/core/window-tree:window-tree-selected-window
           (editor-state-window-tree *editor-state*)))
        (continued nil))
    (run-buffer-switch-guard
     buffer
     (lambda ()
       (unless continued
         (setf continued t)
         (loom/core/window-tree:window-set-buffer window buffer)
         (when on-display
           (funcall on-display)))))
  buffer))

(defvar *file-open-pending-buffers* (make-hash-table :test #'eq :weakness :key)
  "Buffers this file loaded or created whose :AFTER-FILE-OPEN hooks have not run.
A cancelled first display leaves the buffer here until a later visit shows it.")

(defun %run-pending-file-open-hooks (buffer &optional (session *editor-session*))
  (when (remhash buffer *file-open-pending-buffers*)
    (run-session-hooks :after-file-open session buffer)))

(defun %file-open-tick (session time)
  "Run the pending :AFTER-FILE-OPEN hooks of each buffer a window now shows.
The event loop runs :TICK after every command, so a buffer first shown by any
switch (C-x b, the buffer menu, a window command) runs its hooks once, right
after that command. With nothing pending this is one table count."
  (declare (ignore time))
  (when (and *editor-state* (plusp (hash-table-count *file-open-pending-buffers*)))
    (dolist (window (loom/core/window-tree:window-tree-windows
                     (editor-state-window-tree *editor-state*)))
      (%run-pending-file-open-hooks (loom/core/window-tree:window-buffer window) session)))
  nil)

(eval-when (:load-toplevel :execute)
  (register-session-hook :tick :feature/files #'%file-open-tick))

(defun %new-file-open-buffer (buffer)
  (setf (gethash buffer *file-open-pending-buffers*) t)
  buffer)

(defun %visit-existing-file (path &optional on-display)
  "Load PATH, display its file buffer, and refresh recency after the switch.
A buffer loaded by this file runs the :AFTER-FILE-OPEN hooks the first time it
is shown. ON-DISPLAY, when given, is then called with the buffer."
  (let ((buffer
          (or (find-buffer-by-path *editor-session* path)
              (%new-file-open-buffer
               (%load-file-buffer path :name (%file-buffer-name path))))))
    (%show-buffer-in-selected-window
     buffer
     (lambda ()
       (%record-recent-file path)
       (%run-pending-file-open-hooks buffer)
       (when on-display
         (funcall on-display buffer))))
    buffer))

(defun visit-file (path)
  "Show the buffer for an existing PATH in the selected window.

The public form of what FIND-FILE does once it has a path, for callers that
already know which file to open -- a definition jump, for one -- and have no
prompt to run. Returns the buffer, or NIL when PATH does not exist."
  (let ((existing (probe-file (literal-file-path path))))
    (when existing
      (%visit-existing-file existing))))

(defun find-file ()
  "Prompt for a path and show its buffer in the selected window.

Existing files are loaded from disk. A path that does not yet exist opens as
an empty buffer associated with that path, so a later save creates the file."
  (with-prompts
   (minibuffer (editor-state-minibuffer *editor-state*)
               :on-cancel
               (minibuffer-message minibuffer "Quit"))
   ((input "Find file: " :completion-function #'%find-file-candidates))
   (find-file-path input)))

(defun find-file-path (input &key on-display)
  "Show the buffer for the path INPUT names in the selected window, as FIND-FILE
does with its answer, and return the buffer.

A path that does not exist opens as an empty buffer associated with that path.
A directory is reported in the echo area and yields NIL. ON-DISPLAY, when given,
is called with the buffer once it is shown: after the answer when the switch
first asks about an external change, and never when that question is cancelled."
  (let* ((path (literal-file-path input))
         (existing-path (probe-file path))
         (directory-p
           (and existing-path (host-kit:directory-pathname-p existing-path)))
         (existing-buffer
           (unless directory-p
             (find-buffer-by-path *editor-session* (or existing-path path)))))
    (cond
      (directory-p
       (minibuffer-message (editor-state-minibuffer *editor-state*)
                           (format nil "Cannot open directory: ~A" input))
       nil)
      (existing-buffer (%visit-existing-file (or existing-path path) on-display))
      (existing-path (%visit-existing-file existing-path on-display))
      (t
       (let ((buffer (%new-file-open-buffer (%make-file-buffer path))))
         (%show-buffer-in-selected-window
          buffer
          (lambda ()
            (%run-pending-file-open-hooks buffer)
            (when on-display
              (funcall on-display buffer)))))))))

(defun recent-file ()
  "Prompt from the recent-file list and visit the selected path."
  (with-prompts
   (minibuffer (editor-state-minibuffer *editor-state*)
               :on-cancel
               (minibuffer-message minibuffer "Quit"))
   ((path "Recent file: " :completion-function #'%recent-file-candidates))
   (let ((existing-path (probe-file path)))
     (if (and existing-path (not (host-kit:directory-pathname-p existing-path)))
         (%visit-existing-file existing-path)
         (minibuffer-message (editor-state-minibuffer *editor-state*)
                             (format nil "Recent file is unavailable: ~A" path))))))
