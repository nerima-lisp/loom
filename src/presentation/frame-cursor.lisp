(in-package #:loom)

(defun editor-cursor (editor-state)
  "Return the terminal cursor for EDITOR-STATE: the active minibuffer's input
position when a prompt is up, otherwise point in the selected window."
  (let* ((renderer (editor-state-renderer editor-state))
         (minibuffer (editor-state-minibuffer editor-state))
         (file-tree (editor-state-file-tree editor-state))
         (x-offset (%layout-file-tree-width
                    (and file-tree
                         (loom/feature/file-tree:file-tree-visible-p file-tree))
                    (loom-renderer-width renderer)))
         (window (loom/core/window-tree:window-tree-selected-window
                  (editor-state-window-tree editor-state))))
    (or (and minibuffer (%minibuffer-cursor renderer minibuffer))
        (%selected-window-cursor renderer window x-offset))))

(defun %selected-window-cursor (renderer window x-offset)
  "Return the cursor for WINDOW, offset by the file-tree width X-OFFSET."
  (multiple-value-bind (x y)
      (%selected-window-cursor-geometry renderer window x-offset)
    (if (and x y)
        (cl-tty-kit:make-cursor :x x :y y)
        (cl-tty-kit:make-cursor :visible nil))))

(defun %selected-window-cursor-geometry (renderer window x-offset)
  "Return the selected window cursor position, or NIL when it has no area."
  (let ((width (loom/core/window-tree:window-width window))
        (height (%layout-window-content-height window)))
    (unless (or (zerop width) (zerop height))
      (%window-cursor-position renderer window x-offset))))

(defun %window-cursor-position (renderer window x-offset)
  (let* ((buffer (loom/core/window-tree:window-buffer window))
         (line (buffer-visible-point-line buffer))
         (column (buffer-visible-point-column buffer))
         (window-x (loom/core/window-tree:window-x window)))
    (multiple-value-bind (screen-column screen-row gutter-width)
        (%layout-buffer-cell renderer window buffer line column)
      (values (min (+ x-offset window-x gutter-width screen-column)
                   (+ x-offset window-x
                      (1- (loom/core/window-tree:window-width window))))
              (+ (loom/core/window-tree:window-y window) screen-row)))))

(defun %minibuffer-cursor (renderer minibuffer)
  "Return the terminal cursor for an active MINIBUFFER, or NIL when it is not
accepting input.

The minibuffer has no point of its own -- MINIBUFFER-HANDLE-KEY only appends
and backspaces -- so the cursor belongs after the whole prompt-plus-input line
that %LAYOUT-DRAW-MINIBUFFER draws."
  (when (minibuffer-active-p minibuffer)
    (let* ((width (loom-renderer-width renderer))
           (text (%layout-minibuffer-line minibuffer))
           (column (%layout-screen-column renderer text (length text))))
      (cl-tty-kit:make-cursor
       :x (min column (max 0 (1- width)))
       :y (%layout-minibuffer-row (loom-renderer-height renderer))))))
