(in-package #:loom/feature/shell)

(defun %replace-shell-region (buffer start end output)
  (let ((start-position (loom/core/buffer:buffer-offset-position buffer start))
        (end-position (loom/core/buffer:buffer-offset-position buffer end)))
    (loom/core/buffer:buffer-record-undo-boundary buffer)
    (loom/core/buffer:buffer-delete-region
     buffer
     (loom/core/buffer:buffer-position-line start-position)
     (loom/core/buffer:buffer-position-column start-position)
     (loom/core/buffer:buffer-position-line end-position)
     (loom/core/buffer:buffer-position-column end-position)
     :undo-replacement-p t)
    (loom/core/buffer:buffer-set-point-offset buffer start)
    (buffer-insert-string buffer output)
    (loom/core/buffer:buffer-deactivate-mark buffer)))

(defun %show-shell-region-output (output)
  (let* ((name "*Shell Command Output*")
         (buffer (or (find name (registered-buffers *editor-session*)
                           :key #'buffer-name :test #'string=)
                     (register-buffer *editor-session* (make-buffer :name name))))
         (end (loom/core/buffer:buffer-offset-position buffer (length (buffer-text buffer)))))
    (loom/core/buffer:buffer-delete-region
     buffer 0 0 (loom/core/buffer:buffer-position-line end)
     (loom/core/buffer:buffer-position-column end))
    (buffer-set-point buffer 0 0)
    (buffer-insert-string buffer output)
    (buffer-set-point buffer 0 0)
    (buffer-mark-saved buffer)
    (loom/core/window-tree:window-set-buffer
     (loom/core/window-tree:window-tree-selected-window
      (editor-state-window-tree *editor-state*)) buffer)))

(defun %execute-shell-region (buffer start end replace-p directory command)
  (unless (string= command "")
    (handler-case
        (let* ((input (subseq (buffer-text buffer) start end))
               (result (funcall *shell-command-runner* command
                                :directory directory :input input))
               (output (shell-command-result-output result)))
          (if (shell-command-result-success-p result)
              (if replace-p
                  (%replace-shell-region buffer start end output)
                  (%show-shell-region-output output))
              (progn
                (%show-shell-region-output
                 (concatenate 'string output (shell-command-result-error-output result)))
                (minibuffer-message
                 (editor-state-minibuffer *editor-state*)
                 (format nil "Shell command failed with exit code ~D"
                         (shell-command-result-exit-code result))))))
      (error (condition)
        (minibuffer-message (editor-state-minibuffer *editor-state*)
                            (format nil "Shell command error: ~A" condition))))))

(defun shell-command-on-region ()
  "Run a shell command with the active region as standard input."
  (let* ((buffer (loom/core/window-tree:window-buffer
                  (loom/core/window-tree:window-tree-selected-window
                   (editor-state-window-tree *editor-state*))))
         (span (loom/core/buffer:buffer-active-region-span buffer))
         (replace-p (not (null loom/core/command:*current-prefix-argument*)))
         (directory (%shell-command-directory)))
    (cond
      ((null span)
       (minibuffer-message (editor-state-minibuffer *editor-state*) "No active region"))
      ((and replace-p (loom/core/buffer:buffer-read-only-p buffer))
       (minibuffer-message (editor-state-minibuffer *editor-state*) "Buffer is read-only"))
      (t
       (let ((start (loom/core/buffer:buffer-span-start span))
             (end (loom/core/buffer:buffer-span-end span)))
         (with-prompts
          (minibuffer (editor-state-minibuffer *editor-state*) :on-cancel (lambda () nil))
          ((command "Shell command on region: "))
          (%execute-shell-region buffer start end replace-p directory
                                 (string-trim '(#\Space #\Tab #\Newline #\Return) command))))))))
