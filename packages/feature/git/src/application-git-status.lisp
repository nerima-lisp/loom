(in-package #:loom/feature/git)
(progn
  (defstruct git-view-state directory origin rows)
  (defvar *git-view-state* nil)
  (defvar *git-view-pending-keys* nil)
  (defvar *git-view-pending-keymap* nil)

  (defun %git-current-buffer ()
    (loom/core/window-tree:window-buffer
     (loom/core/window-tree:window-tree-selected-window
      (editor-state-window-tree *editor-state*))))

  (defun %git-section-entry-p (entry section)
    (let ((kind (vcs-kit:vcs-status-entry-kind entry)))
      (ecase section
        (:untracked (eq kind :untracked))
        (:staged (and (not (eq kind :untracked))
                      (not (member (vcs-kit:vcs-status-entry-index-status entry)
                                   (list nil ".") :test (function equal)))))
        (:unstaged (and (not (eq kind :untracked))
                        (not (member (vcs-kit:vcs-status-entry-worktree-status entry)
                                     (list nil ".") :test (function equal))))))))

  (defun git-status-link-spans (buffer line text)
    "Return ((START END PATH)) when row LINE of the *Loom-Git-Status* BUFFER,
whose text is TEXT, lists a file; otherwise NIL. PATH is absolute."
    (when (and *git-view-state*
               (string= (loom/core/buffer:buffer-name buffer) *git-status-buffer-name*))
      (let* ((rows (git-view-state-rows *git-view-state*))
             (entry (and (< -1 line (length rows)) (cdr (aref rows line))))
             (file (and entry (vcs-kit:vcs-status-entry-path entry)))
             (directory (git-view-state-directory *git-view-state*)))
        (when (and file directory (> (length text) 2)
                   (string= "  " text :end2 2)
                   (string= file text :start2 2))
          (list (list 2 (length text)
                      (concatenate 'string
                                   (string-right-trim "/" (namestring directory))
                                   "/" file)))))))

  (defun %git-render-status (buffer state snapshot)
    (let ((rows nil)
          (old-line (loom/core/buffer:buffer-point-line buffer)))
      (let ((text
              (with-output-to-string (stream)
                (dolist (section (list :staged :unstaged :untracked))
                  (format stream "~A:~%" (string-capitalize (symbol-name section)))
                  (push nil rows)
                  (dolist (entry (vcs-kit:vcs-status-snapshot-entries snapshot))
                    (when (%git-section-entry-p entry section)
                      (format stream "  ~A~%" (vcs-kit:vcs-status-entry-path entry))
                      (push (cons section entry) rows))))
                (when (vcs-kit:vcs-status-snapshot-branch-head snapshot)
                  (format stream "## ~A~%" (vcs-kit:vcs-status-snapshot-branch-head snapshot))
                  (push nil rows)))))
        (setf (git-view-state-rows state) (coerce (nreverse rows) (quote vector)))
        (%replace-git-result-buffer buffer text)
        (loom/core/buffer:buffer-set-point
         buffer (min old-line (1- (length (git-view-state-rows state)))) 0))))

  (defun %git-refresh-view (buffer state)
    (handler-case
        (let ((snapshot (funcall *git-structured-status-reader* :directory (git-view-state-directory state))))
          (%git-render-status buffer state snapshot)
          (minibuffer-message (editor-state-minibuffer *editor-state*) "Git status refreshed")
          snapshot)
      (vcs-kit:vcs-command-error (condition)
        (let ((result (vcs-kit:vcs-command-error-result condition)))
          (if result
              (progn
                (unless (and (null (vcs-kit:process-result-exit-code result))
                             (git-view-state-rows state))
                  (%replace-git-result-buffer buffer (git-result-text result)))
                (minibuffer-message (editor-state-minibuffer *editor-state*)
                                    (%git-failure-message "status" result)))
              (minibuffer-message (editor-state-minibuffer *editor-state*)
                                  (format nil "Git status error: ~A" condition)))
          result))
      (error (condition)
        (minibuffer-message (editor-state-minibuffer *editor-state*)
                            (format nil "Git status error: ~A" condition))
        nil)))

  (defun git-status-view ()
    (let* ((origin (%git-current-buffer))
           (existing (and *git-view-state*
                          (member (buffer-name origin)
                                  (list *git-status-buffer-name* *git-diff-buffer-name*)
                                  :test (function string=))))
           (directory (if existing
                          (git-view-state-directory *git-view-state*)
                          (%git-status-directory)))
           (buffer (%git-result-buffer *git-status-buffer-name*))
           (state (if existing *git-view-state*
                      (make-git-view-state
                       :directory directory :origin origin
                       :rows (and *git-view-state*
                                  (equal directory (git-view-state-directory *git-view-state*))
                                  (git-view-state-rows *git-view-state*))))))
      (setf *git-view-state* state)
      (loom/core/buffer:buffer-set-major-mode buffer :git-status)
      (unless existing (loom/core/buffer:buffer-set-point buffer 0 0))
      (let ((result (%git-refresh-view buffer state)))
        (when result
          (window-set-buffer
           (loom/core/window-tree:window-tree-selected-window
            (editor-state-window-tree *editor-state*)) buffer))
        result)))

  (defun %git-selected-row ()
    (when (and *git-view-state* (string= (buffer-name (%git-current-buffer))
                                         *git-status-buffer-name*))
      (let* ((rows (git-view-state-rows *git-view-state*))
             (line (loom/core/buffer:buffer-point-line (%git-current-buffer))))
        (and rows (< line (length rows)) (aref rows line)))))

  (defun %git-status-operation (operation)
    (let ((row (%git-selected-row)))
      (if (or (null row) (and (eq operation :discard) (not (eq (car row) :unstaged))))
          (minibuffer-message (editor-state-minibuffer *editor-state*) "No applicable file on this line")
          (let* ((path (format nil ":(literal)~A" (vcs-kit:vcs-status-entry-path (cdr row))))
                 (directory (git-view-state-directory *git-view-state*)))
            (handler-case
                (let ((result (funcall (cdr (assoc operation *git-file-operation-runners*)) path :directory directory)))
                  (if (vcs-kit:process-success-p result)
                      (%git-refresh-view (%git-current-buffer) *git-view-state*)
                      (minibuffer-message (editor-state-minibuffer *editor-state*)
                                          (%git-failure-message (string-downcase (symbol-name operation)) result))))
              (error (condition)
                (minibuffer-message (editor-state-minibuffer *editor-state*)
                                    (format nil "Git ~A error: ~A" operation condition))))))))

  (defun git-status-stage () (%git-status-operation :stage))
  (defun git-status-unstage () (%git-status-operation :unstage))
  (defun git-status-refresh ()
    (when *git-view-state* (%git-refresh-view (%git-current-buffer) *git-view-state*)))
  (defun git-status-quit ()
    (when *git-view-state*
      (window-set-buffer
       (loom/core/window-tree:window-tree-selected-window (editor-state-window-tree *editor-state*))
       (git-view-state-origin *git-view-state*))))
  (defun git-status-open ()
    (let ((row (%git-selected-row)))
      (when row
        (loom/feature/files:find-file-path
         (namestring (merge-pathnames (vcs-kit:vcs-status-entry-path (cdr row))
                                      (git-view-state-directory *git-view-state*)))))))
  (defun git-status-diff ()
    (let ((row (%git-selected-row)))
      (when row
        (let ((path (vcs-kit:vcs-status-entry-path (cdr row)))
              (directory (git-view-state-directory *git-view-state*))
              (staged (eq (car row) :staged)))
          (%display-git-result *git-diff-buffer-name*
                               (lambda () (funcall (cdr (assoc :diff *git-file-operation-runners*)) (format nil ":(literal)~A" path) :directory directory :staged staged))
                               "Git diff refreshed" "diff")))))
  (defun git-status-discard ()
    (let ((row (%git-selected-row))
          (minibuffer (editor-state-minibuffer *editor-state*)))
      (if (and row (eq (car row) :unstaged))
          (loom/feature/buffers:activate-confirmation
           :feature/git minibuffer :git-discard
           :arguments (list (vcs-kit:vcs-status-entry-path (cdr row)))
           :on-cancel (lambda () (minibuffer-message minibuffer "Quit"))
           :on-confirm (lambda (answer)
                         (if (string= answer "yes")
                             (%git-status-operation :discard)
                             (minibuffer-message minibuffer "Git discard cancelled"))))
          (minibuffer-message minibuffer "Select an unstaged file"))))

  (defun %git-status-key-input (session event kind)
    (let* ((state *editor-state*)
           (tree (and state (editor-state-window-tree state)))
           (buffer (and tree (loom/core/window-tree:window-buffer
                              (loom/core/window-tree:window-tree-selected-window tree))))
           (minibuffer (and state (editor-state-minibuffer state)))
           (prefix (and state (loom/core/editor-session:editor-state-prefix-argument state))))
      (cond
        ((and minibuffer (loom/core/minibuffer:minibuffer-active-p minibuffer)) :pass)
        ((not (and (eq kind :key) buffer
                   (eq (loom/core/buffer:buffer-major-mode buffer) :git-status)))
         (setf *git-view-pending-keys* nil)
         :pass)
        (t
         (let* ((keymap (loom/core/command:keymap-for-buffer
                         session buffer (loom/core/editor-session:editor-state-keymap state)))
                (descriptor (loom/core/command:key-event->descriptor event))
                (pending (and (eq keymap *git-view-pending-keymap*) *git-view-pending-keys*))
                (command
                  (and (null pending)
                       (eq (cl-tty-kit:key-event-type event) :character)
                       (null (cl-tty-kit:key-event-modifiers event))
                       (not (and prefix (loom/core/command:prefix-argument-active-p prefix)))
                       (multiple-value-bind (found owner)
                           (loom/core/command:keymap-lookup keymap (list descriptor))
                         (and (stringp found)
                              (eq owner (loom/feature/mode:major-mode-keymap
                                         :git-status (loom/core/editor-session:editor-state-keymap state)))
                              found)))))
           (if command
               (progn
                 (setf *git-view-pending-keys* nil)
                 (minibuffer-message minibuffer nil)
                 (loom/core/editor-session:editor-state-clear-last-yank state)
                 (setf (loom/core/editor-session:editor-state-last-command-kill-p state) nil)
                 (loom/core/command:invoke-key-command command :key (list descriptor) "git-status")
                 :handled)
               (let ((sequence (append pending (list descriptor))))
                 (setf *git-view-pending-keymap* keymap
                       *git-view-pending-keys*
                       (and (eq (loom/core/command:keymap-lookup keymap sequence) :prefix)
                            sequence))
                 :pass)))))))

  (eval-when (:load-toplevel :execute)
    (loom/core/editor-session:register-session-hook :key-input :feature/git
                                                    (function %git-status-key-input))))
