(in-package #:loom)

(defun %layout-completion-labels (renderer items first visible)
  (loop for offset below visible
        collect (loom-renderer-truncate-string
                 renderer
                 (editor-completion-item-label
                  (nth (+ first offset) items))
                 +layout-completion-width+)))

(defun %layout-completion-rows (renderer completion)
  "Return visible labels and the selected row within them."
  (let* ((items (editor-completion-items completion))
         (count (length items))
         (visible (min count +layout-completion-rows+))
         (index (editor-completion-index completion))
         (first (%layout-completion-first-index index count visible)))
    (values (%layout-completion-labels renderer items first visible)
            (- index first))))

(defun %layout-completion-popup-item-count (completion)
  (min (length (editor-completion-items completion))
       +layout-completion-rows+))

(defun %layout-completion-origin
    (renderer window completion height &optional buffer-cell-function)
  "Return a popup origin when the anchor row is visible, its column is
nonnegative, and vertical placement fits; otherwise return NIL."
  (multiple-value-bind (column row)
      (funcall (or buffer-cell-function *layout-buffer-cell-function*)
               renderer
               window
               (loom/core/window-tree:window-buffer window)
               (editor-completion-line completion)
               (editor-completion-column completion))
    (when (and (<= 0 row) (< row height) (<= 0 column))
      (let ((popup-row (%layout-completion-popup-row
                       row
                       (%layout-completion-popup-item-count completion)
                       height)))
        (when popup-row
          (values column popup-row))))))

(defun %layout-active-completion (window)
  (let ((completion (and *editor-state*
                         (editor-state-completion *editor-state*))))
    (when (and completion
               (eq (editor-completion-buffer completion)
                   (loom/core/window-tree:window-buffer window))
               (editor-completion-items completion))
      completion)))

(defun %layout-completion-cells (renderer rows width column)
  (min (- width (min column (1- width)))
       (loop for text in rows
             maximize (loom-renderer-string-width renderer text))))

(defun %layout-draw-completion-row (renderer x y offset text selected cells)
  (loom-renderer-write-string
   renderer x (+ y offset)
   (cl-tty-kit:pad-string
    (loom-renderer-truncate-string renderer text cells)
    cells)
   :style (if (= offset selected)
              +layout-completion-selected-style+
              +layout-completion-style+)))

(defun %layout-draw-completion-popup (renderer window x-offset rows selected
                                       column row gutter-width)
  (let* ((window-width (loom/core/window-tree:window-width window))
         (width (- window-width gutter-width))
         (x (+ x-offset (loom/core/window-tree:window-x window)
               gutter-width (min column (1- width))))
         (y (+ row (loom/core/window-tree:window-y window)))
         (cells (%layout-completion-cells renderer rows width column)))
    (loop for text in rows
          for offset from 0
          do (%layout-draw-completion-row
              renderer x y offset text selected cells))))

(defun %layout-draw-completion-content
    (renderer window x-offset completion buffer-cell-function)
  (let* ((buffer (editor-completion-buffer completion))
         (window-width (loom/core/window-tree:window-width window))
         (gutter-width (%layout-window-gutter-width buffer window-width))
         (width (- window-width gutter-width))
         (height (%layout-window-content-height window)))
    (when (and (plusp width) (plusp height))
      (multiple-value-bind (rows selected)
          (%layout-completion-rows renderer completion)
        (multiple-value-bind (column row)
            (%layout-completion-origin renderer window completion height
                                       buffer-cell-function)
          (when column
            (%layout-draw-completion-popup
             renderer window x-offset rows selected column row gutter-width)))))))

(defun %layout-draw-completion
    (renderer window x-offset &optional buffer-cell-function)
  "Draw the active completion popup for WINDOW."
  (let ((completion (%layout-active-completion window)))
    (when completion
      (%layout-draw-completion-content
       renderer window x-offset completion
       (or buffer-cell-function *layout-buffer-cell-function*)))))
