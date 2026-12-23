(in-package #:loom)

(progn
(defun %layout-write-window-string (renderer x y text &key style)
  (loom-renderer-write-string renderer x y text :style style))
(defun %layout-draw-sticky-header (renderer window x-offset selected-p)
  (let* ((buffer (loom/core/window-tree:window-buffer window))
         (scroll (loom/core/window-tree:window-scroll-line window))
         (narrow-line (loom/core/buffer:buffer-narrow-start-line buffer))
         (absolute (+ scroll narrow-line)))
    (when (and (eq (buffer-major-mode buffer) :common-lisp)
               (> (%layout-window-content-height window) 1)
               (/= scroll (buffer-visible-point-line buffer)))
      (let* ((cache (%syntax-line-cache-for-buffer buffer))
             (forms (loom/feature/syntax-highlighting:syntax-cached-forms-at cache buffer absolute 0))
             (outer (car (last forms))))
        (when (and outer (< (first outer) absolute)
                   (or (> (first outer) narrow-line)
                       (and (= (first outer) narrow-line)
                            (= (loom/core/buffer:buffer-narrow-start-offset buffer)
                               (loom/core/buffer:buffer-position-offset buffer narrow-line 0)))))
          (let* ((text (loom/core/buffer:buffer-line buffer (first outer)))
                 (x (+ x-offset (loom/core/window-tree:window-x window)))
                 (y (loom/core/window-tree:window-y window))
                 (width (loom/core/window-tree:window-width window))
                 (gutter (%layout-window-gutter-width buffer width (%layout-buffer-visible-line-count buffer)))
                 (body-x (%layout-window-body-x (+ x gutter) selected-p)))
            (%layout-write-window-string renderer x y (make-string width :initial-element #\Space))
            (loom/feature/syntax-highlighting:syntax-draw-highlighted-line
             renderer text body-x y (- width gutter) :common-lisp 0
             (loom/feature/syntax-highlighting:syntax-cached-line-tokens cache buffer (first outer) text)))))))))

(defun %layout-draw-window-buffer
    (renderer window x-offset &optional height selected-p)
  "Draw WINDOW's buffer in whichever line-display mode that buffer selects.

When HEIGHT is supplied, draw only that many rows, leaving the caller to draw
the mode line or another footer in the remaining window rows."
  (let* ((buffer (loom/core/window-tree:window-buffer window))
         (x (+ x-offset (loom/core/window-tree:window-x window)))
         (y (loom/core/window-tree:window-y window))
         (width (loom/core/window-tree:window-width window))
         (height (or height (loom/core/window-tree:window-height window)))
         (scroll-line (loom/core/window-tree:window-scroll-line window))
         (scroll-sub-row (loom/core/window-tree:window-scroll-sub-row window))
         (scroll-column (loom/core/window-tree:window-scroll-column window))
         (line-count (%layout-buffer-visible-line-count buffer))
         (truncate-p
           (loom/core/editor-session:buffer-truncate-lines-p
            *editor-state* buffer)))
    (let* ((gutter-width
             (%layout-window-gutter-width buffer width line-count))
           (body-x (%layout-window-body-x (+ x gutter-width) selected-p))
           (body-width (- width gutter-width)))
      (labels ((draw-number (line row)
                 (let* ((diagnostic-width (nth-value 1 (%layout-window-gutter-width buffer width line-count)))
                        (number-width (- gutter-width diagnostic-width)))
                   (when (plusp number-width)
                     (%layout-write-window-string
                      renderer (+ x diagnostic-width) (+ y row)
                      (format nil "~vD " (1- number-width) (1+ line))
                      :style (loom/feature/face:%face-style :line-number)))))
               (draw-gutter ()
                 (when (plusp gutter-width)
                   (if truncate-p
                       (loop for line from scroll-line
                             for row from 0 below
                               (min height (max 0 (- line-count scroll-line)))
                             do (draw-number line row))
                       (let ((row 0)
                             (line scroll-line)
                             (sub-row scroll-sub-row))
                         (loop while (and (< row height) (< line line-count))
                               do (let* ((text
                                           (nth-value
                                            0
                                            (%layout-buffer-line-display buffer line)))
                                         (segments
                                           (loom-renderer-wrap-segments
                                            renderer text body-width)))
                                    (loop for segment-index from sub-row
                                          below (length segments)
                                          while (< row height)
                                          do (when (zerop segment-index)
                                               (draw-number line row))
                                             (incf row))
                                    (incf row
                                          (%layout-visible-image-rows
                                           buffer line body-width
                                           (length segments) sub-row))
                                    (incf line)
                                    (setf sub-row 0))))))))
        (if truncate-p
            (%layout-draw-truncated-buffer
             renderer buffer body-x y body-width height scroll-line
             scroll-column line-count)
            (%layout-draw-wrapped-buffer
             renderer buffer body-x y body-width height scroll-line
             scroll-sub-row line-count))
        (draw-gutter)))))

(defun %layout-draw-truncated-buffer
    (renderer buffer x y width height start-line start-column line-count)
  (let ((mode (buffer-major-mode buffer)))
    (loop for line from start-line
          for row from 0 below height
          while (< line line-count)
          do (multiple-value-bind (text mapping ranges)
                 (%layout-buffer-line-display buffer line)
               (declare (ignore mapping))
               (loom/feature/syntax-highlighting:syntax-draw-highlighted-line
                renderer text x (+ y row) width mode start-column
                (%prepare-syntax-line-tokens buffer line text))
               (%layout-draw-control-ranges renderer text ranges x (+ y row)
                                            width start-column)
               (%layout-draw-indent-guides renderer text x (+ y row) width start-column)))))

(defun %layout-draw-region (renderer window x-offset)
  (let ((span (buffer-active-region-span
               (loom/core/window-tree:window-buffer window))))
    (when span
      (%layout-draw-span renderer window x-offset span +layout-region-style+))))

(defun %layout-draw-matching-paren-at (renderer window x-offset buffer start local)
  (let ((position (buffer-visible-offset-position buffer (+ start local))))
    (when position
      (%layout-draw-line-run
       renderer window x-offset
       (buffer-position-line position)
       (buffer-position-column position)
       (1+ (buffer-position-column position))
       +layout-matching-paren-style+))))

(defun %layout-draw-matching-paren (renderer window x-offset)
  "Mark the parenthesis point is adjacent to, together with its partner."
  (let* ((buffer (loom/core/window-tree:window-buffer window))
         (candidate-p
           (or (buffer-narrowed-p buffer)
               (let* ((line (%layout-visible-line
                             buffer (buffer-point-line buffer)))
                      (column (buffer-point-column buffer)))
                 (or (and (< column (length line))
                          (find (char line column) "()[]{}"))
                     (and (plusp column)
                          (find (char line (1- column)) "()[]{}")))))))
    (when candidate-p
      (let* ((start (buffer-narrow-start-offset buffer))
             (text (buffer-visible-text buffer))
             (offset (max 0 (min (length text)
                                 (- (buffer-point-offset buffer) start)))))
        (multiple-value-bind (paren match) (%matching-paren-offset text offset)
          (when (and paren match)
            (dolist (local (list paren match))
              (%layout-draw-matching-paren-at
               renderer window x-offset buffer start local))))))))

(defun %layout-window-body-x (body-x selected-p)
  (when selected-p
    (%layout-record-selected-body-x body-x))
  body-x)

(defun %layout-record-selected-body-x (body-x)
  (let ((trace-file (uiop:getenv "LOOM_TRACE_LAYOUT")))
    (if (null trace-file)
        (when (or *layout-trace-last-entry*
                  *layout-trace-last-warning-entry*)
          (setf *layout-trace-last-entry* nil
                *layout-trace-last-warning-entry* nil))
        (unless (and *layout-trace-last-entry*
                     (string= trace-file
                              (car *layout-trace-last-entry*))
                     (eql body-x
                          (cdr *layout-trace-last-entry*)))
          (handler-case
              (progn
                (when (zerop (length trace-file))
                  (error "LOOM_TRACE_LAYOUT path must not be empty"))
                (let* ((trace-path
                         (uiop:parse-native-namestring trace-file))
                       (line
                         (json-kit:stringify
                          (json-kit:make-json-object
                           (list (cons "body_x" body-x))))))
                  (when (wild-pathname-p trace-path)
                    (error "LOOM_TRACE_LAYOUT path must not contain wildcards"))
                  (with-open-file (stream trace-path
                                          :direction :output
                                          :if-exists :append
                                          :if-does-not-exist :create)
                    (write-line line stream)
                    (finish-output stream)))
                (setf *layout-trace-last-entry* (cons trace-file body-x))
                (when (and *layout-trace-last-warning-entry*
                           (string= trace-file
                                    (car *layout-trace-last-warning-entry*))
                           (eql body-x
                                (cdr *layout-trace-last-warning-entry*)))
                  (setf *layout-trace-last-warning-entry* nil))
                nil)
            (error (condition)
              (unless (and *layout-trace-last-warning-entry*
                           (string= trace-file
                                    (car *layout-trace-last-warning-entry*))
                           (eql body-x
                                (cdr *layout-trace-last-warning-entry*)))
                (setf *layout-trace-last-warning-entry*
                      (cons trace-file body-x))
                (handler-case
                    (let ((logger
                            (log-kit:make-logger
                             :name "loom.layout-trace"
                             :handler
                             (log-kit:make-text-handler :stream *error-output*)
                             :level log-kit:+level-warn+)))
                      (log-kit:log-warn
                       logger
                       "Could not append LOOM_TRACE_LAYOUT"
                       :error-type (type-of condition)))
                  (error () nil)))))))))
