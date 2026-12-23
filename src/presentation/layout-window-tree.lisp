(in-package #:loom)

(defun %layout-draw-window-overlays
    (renderer leaf x-offset selected-p buffer-cell-function)
  (let* ((buffer (loom/core/window-tree:window-buffer leaf))
         (mode (buffer-major-mode buffer))
         (display-lines
           (when (or (eq mode :markdown) (eq mode :org))
             (loom/feature/mode:major-mode-display-lines
              (buffer-visible-text buffer)
              mode))))
    (%layout-draw-window-buffer
     renderer leaf x-offset (%layout-window-content-height leaf) selected-p)
    (%layout-draw-mode-display-lines
     renderer leaf buffer x-offset display-lines
     (loom/core/window-tree:window-scroll-line leaf))
    (%layout-draw-diagnostics renderer leaf x-offset)
    (%layout-draw-region renderer leaf x-offset)
    (%layout-draw-matching-paren renderer leaf x-offset)
    (progn (%layout-draw-isearch renderer leaf x-offset) (%layout-draw-sticky-header renderer leaf x-offset selected-p))
    (progn
      (%layout-draw-completion renderer leaf x-offset buffer-cell-function)
      (when selected-p (%layout-draw-hover renderer leaf x-offset)))))

(defun %layout-draw-window-separator (renderer leaf x-offset)
  (when (and (plusp (loom/core/window-tree:window-x leaf))
             (plusp (loom/core/window-tree:window-height leaf)))
    (loom-renderer-draw-vertical-line
     renderer (1- (+ x-offset (loom/core/window-tree:window-x leaf)))
     (loom/core/window-tree:window-y leaf)
     (loom/core/window-tree:window-height leaf)))
  (when (and (plusp (loom/core/window-tree:window-y leaf))
             (plusp (loom/core/window-tree:window-width leaf)))
    (loom-renderer-draw-horizontal-line
     renderer (+ x-offset (loom/core/window-tree:window-x leaf))
     (1- (loom/core/window-tree:window-y leaf))
     (loom/core/window-tree:window-width leaf)))
  renderer)

(defun %layout-draw-windows (renderer window-tree x-offset
                             buffer-cell-function &optional workspace-name)
  "Draw every leaf window and the separators in WINDOW-TREE."
  (let ((leaves (loom/core/window-tree:window-tree-windows window-tree))
        (selected (loom/core/window-tree:window-tree-selected-window window-tree)))
    (dolist (leaf leaves)
      (%layout-draw-window-overlays renderer leaf x-offset
                                    (eq leaf selected) buffer-cell-function)
      (when (%terminal-synchronized-output-p)
        (%layout-draw-window-links renderer leaf x-offset)))
    (dolist (leaf leaves)
      (%layout-draw-window-separator renderer leaf x-offset))
    (dolist (leaf leaves)
      (%layout-draw-window-mode-line renderer leaf x-offset (eq leaf selected) workspace-name)))
  renderer)
