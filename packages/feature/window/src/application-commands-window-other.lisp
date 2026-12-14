(in-package #:loom/feature/window)

(defun %other-window ()
  "Return the window C-x o would select next, or NIL when there is only one."
  (let* ((tree (editor-state-window-tree *editor-state*))
         (windows (window-tree-windows tree)))
    (when (rest windows)
      (nth (mod (1+ (position (window-tree-selected-window tree) windows))
                (length windows))
           windows))))

(defun %select-other-window-for-display ()
  "Select the next window, first splitting a lone window top and bottom."
  (let ((tree (editor-state-window-tree *editor-state*)))
    (if (%other-window)
        (window-select-next tree)
        (window-split tree (window-tree-selected-window tree) :horizontal))))

(defun find-file-other-window ()
  "Prompt for a path and show its buffer in the other window (C-x 4 f)."
  (with-prompts
   (minibuffer (editor-state-minibuffer *editor-state*)
               :on-cancel
               (minibuffer-message minibuffer "Quit"))
   ((input "Find file in other window: "))
   (%select-other-window-for-display)
   (find-file-path input)))

(defun switch-to-buffer-other-window ()
  "Prompt for a buffer name and show it in the other window (C-x 4 b)."
  (with-prompts
   (minibuffer (editor-state-minibuffer *editor-state*)
               :on-cancel
               (minibuffer-message minibuffer "Quit"))
   ((name "Switch to buffer in other window: "
          :completion-function
          (lambda (input)
            (declare (ignore input))
            (mapcar #'buffer-name (registered-buffers *editor-session*))))) 
   (let ((match (find-buffer-by-name *editor-session* name)))
     (if match
         (let ((window (progn (%select-other-window-for-display)
                              (window-tree-selected-window
                               (editor-state-window-tree *editor-state*))))
               (continued nil))
           (run-buffer-switch-guard
            match
            (lambda ()
              (unless continued
                (setf continued t)
                (window-set-buffer window match)))))
         (minibuffer-message minibuffer
                             (format nil "No such buffer: ~A" name))))))

(defun %scroll-other-window (delta)
  "Scroll the other window by a page toward DELTA's sign and keep its point in view."
  (let ((other (%other-window)))
    (if (null other)
        (minibuffer-message (editor-state-minibuffer *editor-state*) "No other window")
        (let* ((buffer (window-buffer other))
               (target (%scroll-window-target-line other buffer delta))
               (top (+ (loom/core/buffer:buffer-narrow-start-line buffer) target))
               (bottom (+ top (1- (%scroll-page-size (window-height other)))))
               (offset (max (loom/core/buffer:buffer-narrow-start-offset buffer)
                            (min (window-point-offset other)
                                 (loom/core/buffer:buffer-narrow-end-offset buffer))))
               (position (loom/core/buffer:buffer-offset-position buffer offset))
               (line (loom/core/buffer:buffer-position-line position))
               (new-line (max top (min line bottom))))
          (setf (window-scroll-line other) target
                (window-scroll-sub-row other) 0)
          (unless (= new-line line)
            (window-set-point-offset
             other
             (loom/core/buffer:buffer-clamped-position-offset
              buffer new-line (loom/core/buffer:buffer-position-column position))))))))

(defun scroll-other-window ()
  "Scroll the other window down by a page, repeating for the prefix (C-M-v)."
  (repeat-command
   (lambda () (%scroll-other-window 1))
   (lambda () (%scroll-other-window -1))))
