(in-package #:loom/feature/startup-screen)

(defvar *startup-screen-source*
  nil)

(defvar *startup-screen-entries*
  nil)

(defun startup-screen ()
  "Display the startup screen."
  (let* ((all
          (loom/core/editor-session:editor-state-recent-files
           loom/core/editor-session:*editor-state*))
         (recent (subseq all 0 (min 10 (length all)))))
    (multiple-value-bind (projects recovery last-p)
        (funcall *startup-screen-source*
                 recent
                 (function loom/feature/lifecycle:recovery-body-count))
      (let* ((buffer
              (loom/feature/buffers:ensure-result-buffer
               loom/core/editor-session:*editor-session*
               "*Loom*"))
             (entries nil)
             (text
              (with-output-to-string (stream)
                (labels ((row (label action)
                           (format stream "~A~%" label)
                           (push action entries)))
                  (row "Loom" nil)
                  (when (plusp recovery)
                    (row (format nil "~D recoverable file(s)" recovery)
                         (list :recovery)))
                  (dolist (path recent)
                    (row (format nil "File: ~A" path) (list :file path)))
                  (dolist (root projects)
                    (row (format nil "Project: ~A" root) (list :project root)))
                  (when last-p
                    (row "Previous session" (list :session)))))))
        (setf *startup-screen-entries* (coerce (nreverse entries)
                                               (quote vector)))
        (loom/core/buffer:buffer-set-read-only buffer nil)
        (let ((last (1- (loom/core/buffer:buffer-line-count buffer))))
          (loom/core/buffer:buffer-delete-region buffer
                                                 0
                                                 0
                                                 last
                                                 (length
                                                  (loom/core/buffer:buffer-line
                                                   buffer
                                                   last))))
        (loom/core/buffer:buffer-set-point buffer 0 0)
        (loom/core/buffer:buffer-insert-string buffer text)
        (loom/core/buffer:buffer-mark-saved buffer)
        (loom/core/buffer:buffer-set-read-only buffer t)
        (loom/core/buffer:buffer-set-major-mode buffer :startup-screen)
        (loom/core/window-tree:window-set-buffer
         (loom/core/window-tree:window-tree-selected-window
          (loom/core/editor-session:editor-state-window-tree
           loom/core/editor-session:*editor-state*))
         buffer)
        buffer))))

(defun startup-screen-visit ()
  "Visit the item at point."
  (let* ((window
          (loom/core/window-tree:window-tree-selected-window
           (loom/core/editor-session:editor-state-window-tree
            loom/core/editor-session:*editor-state*)))
         (line
          (loom/core/buffer:buffer-point-line
           (loom/core/window-tree:window-buffer window)))
         (item
          (and *startup-screen-entries*
               (< line (length *startup-screen-entries*))
               (aref *startup-screen-entries* line))))
    (case (first item)
      (:recovery (loom/feature/lifecycle:list-recoverable-files))
      (:file (loom/feature/files:find-file-path (second item)))
      (:project
       (let ((*default-pathname-defaults* (pathname (second item))))
         (loom/feature/project:project-find-file)))
      (:session (loom/feature/session:restore-automatic-session)))))
