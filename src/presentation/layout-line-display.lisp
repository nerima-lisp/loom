(in-package #:loom)

(defun %layout-buffer-line-display (buffer line)
  "Return BUFFER's line with tabs expanded and source-to-display indexes."
  (let* ((tab-width (%layout-mode-tab-width (%layout-buffer-major-mode buffer)))
         (key (list (loom/core/buffer:buffer-version buffer)
                    (loom/core/buffer:buffer-narrow-start-offset buffer)
                    (loom/core/buffer:buffer-narrow-end-offset buffer)
                    tab-width))
         (cache (gethash buffer *layout-display-line-caches*)))
    (unless (and cache (equal key (car cache)))
      (setf cache (cons key (make-hash-table :test (function equal)))
            (gethash buffer *layout-display-line-caches*) cache))
    (let ((entry (or (gethash line (cdr cache))
                     (setf (gethash line (cdr cache))
                           (multiple-value-list
                            (%loom-renderer-expand-buffer-text
                             (%layout-visible-line buffer line) tab-width))))))
      (values-list entry))))

(progn
  (defun %terminal-l1-p ()
    (let ((capabilities loom/feature/ui-report:*terminal-capabilities*))
      (and capabilities (loom/feature/ui-report:l1-enabled-p capabilities))))
  (defun %layout-draw-indent-guides (renderer text x y width start-column)
    (when (and (plusp (length text)) (char= (char text 0) #\Space) (%terminal-l1-p))
      (let ((style (loom/feature/face:%face-style :syntax-comment)))
        (loop for column from 0 below (min (length text) (+ start-column width))
              while (char= (char text column) #\Space)
              when (and (zerop (mod column 4))
                        (<= start-column column)
                        (< column (+ start-column width)))
                do (loom-renderer-write-string renderer (+ x (- column start-column)) y "│" :style style))))))

(defun %layout-draw-control-ranges (renderer text ranges x y width start-column)
  (dolist (range ranges)
    (destructuring-bind (start end cell) range
      (let* ((visible-start (max cell start-column))
             (visible-end (min (+ cell (- end start)) (+ start-column width))))
        (when (< visible-start visible-end)
          (loom-renderer-write-string renderer (+ x (- visible-start start-column)) y
           (subseq text (+ start (- visible-start cell))
                   (+ start (- visible-end cell)))
           :style (quote (:face :control-character))))))))
