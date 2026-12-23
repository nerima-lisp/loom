(in-package #:loom)

(defun %visual-row-layout (session buffer logical-line window-width)
  (let ((renderer (editor-state-renderer session)))
    (when renderer
      (let ((visible-line (- logical-line (loom/core/buffer:buffer-narrow-start-line buffer))))
        (multiple-value-bind (visible-text visible-mapping)
            (%layout-buffer-line-display buffer visible-line)
          (let* ((entry (if (loom/core/buffer:buffer-narrowed-p buffer)
                            (let* ((cache (cdr (gethash buffer *layout-display-line-caches*)))
                                   (key (list :absolute logical-line)))
                              (or (gethash key cache)
                                  (setf (gethash key cache)
                                        (multiple-value-list
                                         (%loom-renderer-expand-buffer-text
                                          (buffer-line buffer logical-line)
                                          (%layout-mode-tab-width (buffer-major-mode buffer)))))))
                            (list visible-text visible-mapping)))
                 (text (first entry))
                 (mapping (second entry))
                 (prefix-widths (%loom-renderer-cell-prefix-widths text))
                 (body-width (- window-width (%layout-window-gutter-width buffer window-width)))
                 (ranges (loom-renderer-wrap-segments renderer text body-width))
                 (source-column 0)
                 (last-column (1- (length mapping))))
            (loop for range in ranges
                  collect (let ((start source-column))
                            (loop while (and (< source-column last-column)
                                             (< (aref mapping source-column) (cdr range)))
                                  do (incf source-column))
                            (let* ((end source-column)
                                   (segment-start (aref prefix-widths (car range)))
                                   (widths (make-array (1+ (- end start)) :initial-element 0)))
                              (loop for column from start to end
                                    for index from 0
                                    do (setf (aref widths index)
                                             (- (aref prefix-widths (aref mapping column)) segment-start)))
                              (list start end widths))))))))))

(eval-when (:load-toplevel :execute)
  (register-visual-row-layout :core/presentation
                              (function %visual-row-layout)))
