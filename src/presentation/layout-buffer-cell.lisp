(in-package #:loom)

(defun %layout-buffer-cell (renderer window buffer line column)
  "Return LINE/COLUMN's (COLUMN, ROW) within WINDOW's text body.

The completion popup and cursor both use this geometry so they stay anchored to
the same body cells."
  (let* ((window-width (loom/core/window-tree:window-width window))
         (gutter-width (%layout-window-gutter-width buffer window-width))
         (body-width (- window-width gutter-width)))
    (multiple-value-bind (column row)
        (if (loom/core/editor-session:buffer-truncate-lines-p *editor-state* buffer)
            (%truncated-cell renderer window buffer line column)
            (%wrapped-cell renderer window buffer body-width line column))
      (values column row gutter-width))))

(defun %truncated-cell (renderer window buffer line column)
  "Return LINE/COLUMN's cell and row inside a one-row-per-line window."
  (multiple-value-bind (text mapping)
      (%layout-buffer-line-display buffer line)
    (values (- (%layout-screen-column
                renderer text
                (aref mapping (min (max column 0) (1- (length mapping)))))
               (loom/core/window-tree:window-scroll-column window))
            (- line (loom/core/window-tree:window-scroll-line window)))))

(defun %wrapped-cell (renderer window buffer width line column)
  "Return LINE/COLUMN's (COLUMN ROW) inside a window that wraps long lines.

The row is counted from the window's own (line, segment) origin, which
%LAYOUT-KEEP-WRAPPED-POINT-VISIBLE has already moved to keep point on screen;
the walk is therefore bounded by the window height."
  (multiple-value-bind (text mapping)
      (%layout-buffer-line-display buffer line)
    (let* ((display-column
             (aref mapping (min (max column 0) (1- (length mapping)))))
           (segments (loom-renderer-wrap-segments renderer text width))
           (index (%loom-segment-index segments display-column))
           (segment (nth index segments)))
      (values (loom-renderer-segment-cells
               renderer text segment display-column)
              (or (%layout-rows-between
                   renderer buffer width
                   (loom/core/window-tree:window-scroll-line window)
                   (loom/core/window-tree:window-scroll-sub-row window)
                   line index
                   (%layout-window-content-height window))
                  0)))))

(defun %layout-visible-buffer-cell (renderer window buffer line column)
  (let* ((window-width (loom/core/window-tree:window-width window))
         (gutter (%layout-window-gutter-width buffer window-width))
         (width (- window-width gutter))
         (height (%layout-window-content-height window)))
    (when (and (plusp width) (plusp height))
      (if (loom/core/editor-session:buffer-truncate-lines-p *editor-state* buffer)
          (multiple-value-bind (x y) (%truncated-cell renderer window buffer line column)
            (when (and (<= 0 y) (< y height))
              (values x y gutter)))
          (multiple-value-bind (text mapping) (%layout-buffer-line-display buffer line)
            (let* ((display-column (aref mapping (min (max column 0) (1- (length mapping)))))
                   (segments (loom-renderer-wrap-segments renderer text width))
                   (index (%loom-segment-index segments display-column))
                   (row (%layout-rows-between renderer buffer width
                                              (loom/core/window-tree:window-scroll-line window)
                                              (loom/core/window-tree:window-scroll-sub-row window)
                                              line index (1- height))))
              (when row
                (values (loom-renderer-segment-cells renderer text (nth index segments) display-column)
                        row gutter))))))))

(defun %layout-window-point-position (window)
  (let ((buffer (loom/core/window-tree:window-buffer window)))
    (if (and *editor-state*
             (eq window (loom/core/window-tree:window-tree-selected-window
                         (editor-state-window-tree *editor-state*))))
        (values (buffer-visible-point-line buffer)
                (buffer-visible-point-column buffer))
        (let* ((offset (max (loom/core/buffer:buffer-narrow-start-offset buffer)
                            (min (loom/core/window-tree:window-point-offset window)
                                 (loom/core/buffer:buffer-narrow-end-offset buffer))))
               (position (loom/core/buffer:buffer-visible-offset-position buffer offset)))
          (values (loom/core/buffer:buffer-position-line position)
                  (loom/core/buffer:buffer-position-column position))))))
