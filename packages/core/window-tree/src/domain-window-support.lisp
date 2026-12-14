(in-package #:loom/core/window-tree)

(defgeneric %window-collect-leaves (node)
  (:documentation
   "Return every WINDOW-LEAF under NODE in depth-first order,
first child before second child.")
  (:method ((node window-leaf)) (list node))
  (:method ((node window-split-node))
    (append (%window-collect-leaves (first (window-split-node-children node)))
            (%window-collect-leaves (second (window-split-node-children node))))))

(defconstant +window-min-width+ 2
  "Narrowest window: one body column plus the column the separator may cover.")
(defconstant +window-min-height+ 2
  "Shortest window: one body row plus its mode line.")

(defun %window-axis-direction (axis)
  "Return the split direction that divides AXIS (:HEIGHT or :WIDTH)."
  (ecase axis (:height :horizontal) (:width :vertical)))

(defun %window-min-size (node axis)
  "Return the smallest extent NODE can occupy along AXIS."
  (if (window-leaf-p node)
      (ecase axis (:height +window-min-height+) (:width +window-min-width+))
      (let ((first-size (%window-min-size (first (window-split-node-children node)) axis))
            (second-size (%window-min-size (second (window-split-node-children node)) axis)))
        (if (eq (window-split-node-direction node) (%window-axis-direction axis))
            (+ first-size second-size)
            (max first-size second-size)))))

(defun %window-extent (node axis)
  "Return the extent NODE currently occupies along AXIS."
  (cond
    ((window-leaf-p node)
     (ecase axis (:height (window-leaf-height node)) (:width (window-leaf-width node))))
    ((eq (window-split-node-direction node) (%window-axis-direction axis))
     (+ (%window-extent (first (window-split-node-children node)) axis)
        (%window-extent (second (window-split-node-children node)) axis)))
    (t (%window-extent (first (window-split-node-children node)) axis))))

(defun %window-split-sizes (total ratio min-first min-second)
  "Divide TOTAL cells between two children; the first child gets RATIO of it.
Both children keep their minimum when TOTAL can hold both. Returns
(VALUES FIRST SECOND)."
  (let* ((second-size (floor (* total (- 1 ratio))))
         (first-size (- total second-size)))
    (when (>= total (+ min-first min-second))
      (setf first-size (max min-first (min first-size (- total min-second)))))
    (values first-size (- total first-size))))

(defgeneric %window-layout (node x y w h)
  (:documentation
   "Recompute every leaf rect under NODE to fill (X Y W H), dividing each
WINDOW-SPLIT-NODE by its ratio with %WINDOW-SPLIT-SIZES.")
  (:method ((node window-leaf) x y w h)
    (setf (window-leaf-x node) x
          (window-leaf-y node) y
          (window-leaf-width node) w
          (window-leaf-height node) h))
  (:method ((node window-split-node) x y w h)
    (destructuring-bind (first-child second-child) (window-split-node-children node)
      (ecase (window-split-node-direction node)
        (:horizontal
         (let ((h1 (%window-split-sizes h (window-split-node-ratio node)
                                        (%window-min-size first-child :height)
                                        (%window-min-size second-child :height))))
           (%window-layout first-child x y w h1)
           (%window-layout second-child x (+ y h1) w (- h h1))))
        (:vertical
         (let ((w1 (%window-split-sizes w (window-split-node-ratio node)
                                        (%window-min-size first-child :width)
                                        (%window-min-size second-child :width))))
           (%window-layout first-child x y w1 h)
           (%window-layout second-child (+ x w1) y (- w w1) h)))))))
