(in-package #:loom)

(defun %layout-follow-truncated-line (window buffer height)
  (declare (ignore buffer))
  (when (plusp height)
    (let ((point-line (%layout-window-point-position window))
          (scroll-line (loom/core/window-tree:window-scroll-line window)))
      (cond ((< point-line scroll-line)
             (setf (loom/core/window-tree:window-scroll-line window) point-line))
            ((>= point-line (+ scroll-line height))
             (setf (loom/core/window-tree:window-scroll-line window)
                   (- point-line (1- height))))))))

(defun %layout-follow-truncated-column (renderer window buffer width)
  (when (plusp width)
    (multiple-value-bind (line column) (%layout-window-point-position window)
      (multiple-value-bind (text mapping) (%layout-buffer-line-display buffer line)
        (let ((point-column (%layout-screen-column renderer text
                              (aref mapping (min column (1- (length mapping))))))
              (scroll-column (loom/core/window-tree:window-scroll-column window)))
          (cond ((< point-column scroll-column)
                 (setf (loom/core/window-tree:window-scroll-column window) point-column))
                ((>= point-column (+ scroll-column width))
                 (setf (loom/core/window-tree:window-scroll-column window)
                       (- point-column (1- width))))))))))

(defun %layout-keep-truncated-point-visible (renderer window)
  (let* ((height (%layout-window-content-height window))
         (buffer (loom/core/window-tree:window-buffer window))
         (window-width (loom/core/window-tree:window-width window))
         (width (- window-width
                   (%layout-window-gutter-width buffer window-width))))
    (%layout-follow-truncated-line window buffer height)
    (%layout-follow-truncated-column renderer window buffer width)))

(defun %layout-keep-wrapped-point-visible (renderer window)
  "Follow point in a window that wraps a logical line across several rows.

The viewport is a (line, segment) pair rather than a line. When point is above
it the pair simply becomes point's own; when point is below, the pair is walked
back HEIGHT-1 rows from point instead of forward from the old position, so a
jump to a distant line costs the window's height rather than the jump."
  (let* ((height (%layout-window-content-height window))
         (buffer (loom/core/window-tree:window-buffer window))
         (window-width (loom/core/window-tree:window-width window))
         (width (- window-width
                   (%layout-window-gutter-width buffer window-width))))
    (when (and (plusp height) (plusp width))
      (setf (loom/core/window-tree:window-scroll-column window) 0)
      (multiple-value-bind (point-line point-row)
          (%layout-wrapped-point-location renderer window buffer width)
        (%layout-follow-wrapped-point
         renderer window buffer width height point-line point-row)))))

(defun %layout-wrapped-point-location (renderer window buffer width)
  (multiple-value-bind (line source-column) (%layout-window-point-position window)
    (multiple-value-bind (text mapping) (%layout-buffer-line-display buffer line)
      (let* ((column (aref mapping (min source-column (1- (length mapping)))))
             (segments (loom-renderer-wrap-segments renderer text width)))
        (values line (%loom-segment-index segments column))))))

(defun %layout-point-before-viewport-p
    (point-line point-row scroll-line scroll-row)
  (or (< point-line scroll-line)
      (and (= point-line scroll-line) (< point-row scroll-row))))

(defun %layout-point-fits-viewport-p
    (renderer buffer width scroll-line scroll-row point-line point-row height)
  (%layout-rows-between renderer buffer width
                         scroll-line scroll-row point-line point-row
                         (1- height)))

(defun %layout-follow-wrapped-point
    (renderer window buffer width height point-line point-row)
  (let ((scroll-line (loom/core/window-tree:window-scroll-line window))
        (scroll-row (loom/core/window-tree:window-scroll-sub-row window)))
    (cond
      ((%layout-point-before-viewport-p
        point-line point-row scroll-line scroll-row)
       (setf (loom/core/window-tree:window-scroll-line window) point-line
             (loom/core/window-tree:window-scroll-sub-row window) point-row))
      ((not (%layout-point-fits-viewport-p
             renderer buffer width scroll-line scroll-row
             point-line point-row height))
       (multiple-value-bind (new-line new-row)
           (%layout-row-back renderer buffer width point-line point-row
                             (1- height))
         (setf (loom/core/window-tree:window-scroll-line window) new-line
               (loom/core/window-tree:window-scroll-sub-row window) new-row))))))

(defun %layout-keep-point-visible (renderer window)
  "Adjust WINDOW's viewport so its buffer point remains in its rectangle."
  (if (loom/core/editor-session:buffer-truncate-lines-p *editor-state* (loom/core/window-tree:window-buffer window))
      (%layout-keep-truncated-point-visible renderer window)
      (%layout-keep-wrapped-point-visible renderer window)))
