(in-package #:loom/feature/window)

(defun %resize-selected-window (axis direction)
  "Grow (DIRECTION 1) or shrink (-1) the selected window along AXIS by the prefix."
  (let* ((tree (editor-state-window-tree *editor-state*))
         (delta (* direction (or *current-prefix-argument* 1))))
    (when (and (/= delta 0)
               (zerop (window-enlarge tree (window-tree-selected-window tree)
                                      axis delta)))
      (minibuffer-message (editor-state-minibuffer *editor-state*)
                          "Cannot resize window"))))

(defun enlarge-window ()
  "Make the selected window taller by the prefix, or one row (C-x ^)."
  (%resize-selected-window :height 1))

(defun shrink-window-horizontally ()
  "Make the selected window narrower by the prefix, or one column (C-x {)."
  (%resize-selected-window :width -1))

(defun enlarge-window-horizontally ()
  "Make the selected window wider by the prefix, or one column (C-x })."
  (%resize-selected-window :width 1))

(defun balance-windows ()
  "Give every window the same size (C-x +)."
  (window-tree-balance (editor-state-window-tree *editor-state*)))
