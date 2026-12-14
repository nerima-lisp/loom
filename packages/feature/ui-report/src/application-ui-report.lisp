(in-package #:loom/feature/ui-report)

(defun loom-ui-report ()
  "Show what the startup probe learned about the terminal in *Loom-UI-Report*."
  (let* ((state loom/core/editor-session:*editor-state*)
         (session (loom/core/editor-session:editor-state-session state))
         (buffer (loom/feature/buffers:ensure-result-buffer session "*Loom-UI-Report*"))
         (window (loom/core/window-tree:window-tree-selected-window
                  (loom/core/editor-session:editor-state-window-tree state)))
         (old-text (loom/core/buffer:buffer-text buffer)))
    (loom/core/buffer:buffer-widen buffer)
    (unless (zerop (length old-text))
      (let ((end (loom/core/buffer:buffer-offset-position buffer (length old-text))))
        (loom/core/buffer:buffer-delete-region
         buffer 0 0
         (loom/core/buffer:buffer-position-line end)
         (loom/core/buffer:buffer-position-column end))))
    (loom/core/buffer:buffer-insert-string
     buffer (terminal-capabilities-report *terminal-capabilities*))
    (loom/core/buffer:buffer-set-point buffer 0 0)
    (loom/core/window-tree:window-set-buffer window buffer)
    (loom/core/buffer:buffer-mark-saved buffer)
    buffer))
