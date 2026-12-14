(in-package #:loom/test)

(defun %window-sizes (tree)
  (mapcar (lambda (window) (list (window-width window) (window-height window)))
          (window-tree-windows tree)))

(defun %window-tiles-area-p (tree)
  "True when the leaves of TREE cover every cell of its area exactly once."
  (let ((cells (make-hash-table :test #'equal)) (count 0))
    (dolist (window (window-tree-windows tree))
      (dotimes (dx (window-width window))
        (dotimes (dy (window-height window))
          (incf (gethash (list (+ (window-x window) dx) (+ (window-y window) dy)) cells 0))
          (incf count))))
    (and (= count (* (window-tree-width tree) (window-tree-height tree)))
         (loop for n being the hash-values of cells always (= n 1)))))

(describe
  "window-enlarge"
  (it
    "moves the stacked split by DELTA rows and keeps the other cells"
    (let* ((tree (make-window-tree :scratch 20 10))
           (top (window-tree-selected-window tree))
           (bottom (window-split tree top :horizontal)))
      (expect (window-enlarge tree top :height 2) :to-equal 2)
      (expect (window-height top) :to-equal 7)
      (expect (window-height bottom) :to-equal 3)
      (expect (window-y bottom) :to-equal 7)
      (expect (window-enlarge tree bottom :height 1) :to-equal 1)
      (expect (window-height top) :to-equal 6)
      (expect (window-height bottom) :to-equal 4)))

  (it
    "shrinks with a negative DELTA and moves a side-by-side split by columns"
    (let* ((tree (make-window-tree :scratch 20 10))
           (left (window-tree-selected-window tree))
           (right (window-split tree left :vertical)))
      (expect (window-enlarge tree left :width -3) :to-equal -3)
      (expect (window-width left) :to-equal 7)
      (expect (window-width right) :to-equal 13)
      (expect (window-x right) :to-equal 7)
      (expect (window-height left) :to-equal 10)))

  (it
    "stops at the minimum size of the sibling and of the window itself"
    (let* ((tree (make-window-tree :scratch 20 10))
           (top (window-tree-selected-window tree))
           (bottom (window-split tree top :horizontal)))
      (expect (window-enlarge tree top :height 100) :to-equal 3)
      (expect (window-height top) :to-equal 8)
      (expect (window-height bottom) :to-equal 2)
      (expect (window-enlarge tree top :height 1) :to-equal 0)
      (expect (window-enlarge tree top :height -100) :to-equal -6)
      (expect (window-height top) :to-equal 2)
      (expect (window-height bottom) :to-equal 8)))

  (it
    "does nothing when no split encloses the window on that axis"
    (let* ((tree (make-window-tree :scratch 20 10))
           (left (window-tree-selected-window tree))
           (right (window-split tree left :vertical)))
      (expect (window-enlarge tree right :height 3) :to-equal 0)
      (expect (window-enlarge tree right :width 0) :to-equal 0)
      (expect (%window-sizes tree) :to-equal '((10 10) (10 10)))
      (let ((single (make-window-tree :scratch 20 10)))
        (expect (window-enlarge single (window-tree-selected-window single) :width 2)
                :to-equal 0))))

  (it
    "resizes through the nearest enclosing split on the requested axis"
    (let* ((tree (make-window-tree :scratch 20 12))
           (top (window-tree-selected-window tree))
           (bottom (window-split tree top :horizontal))
           (bottom-right (window-split tree bottom :vertical)))
      (expect (window-enlarge tree bottom-right :height 2) :to-equal 2)
      (expect (window-height top) :to-equal 4)
      (expect (window-height bottom) :to-equal 8)
      (expect (window-height bottom-right) :to-equal 8)
      (expect (window-enlarge tree bottom-right :width 4) :to-equal 4)
      (expect (window-width bottom) :to-equal 6)
      (expect (window-width bottom-right) :to-equal 14)))

  (it
    "keeps the proportion when the terminal is resized"
    (let* ((tree (make-window-tree :scratch 20 10))
           (top (window-tree-selected-window tree))
           (bottom (window-split tree top :horizontal)))
      (window-enlarge tree top :height 2)
      (window-tree-resize tree 20 20)
      (expect (window-height top) :to-equal 14)
      (expect (window-height bottom) :to-equal 6)
      (window-tree-resize tree 20 5)
      (expect (window-height top) :to-equal 3)
      (expect (window-height bottom) :to-equal 2)))

  (it
    "persists the ratio in the layout and restores a layout without one evenly"
    (let* ((tree (make-window-tree :scratch 20 10))
           (top (window-tree-selected-window tree)))
      (window-split tree top :horizontal)
      (expect (window-tree-layout tree)
              :to-equal '(:split :horizontal (:leaf :scratch 0) (:leaf :scratch 0)))
      (window-enlarge tree top :height 2)
      (let* ((layout (window-tree-layout tree))
             (restored (make-window-tree-from-layout layout 20 10)))
        (expect layout :to-equal
                '(:split :horizontal (:leaf :scratch 0) (:leaf :scratch 0) 7/10))
        (expect (%window-sizes restored) :to-equal '((20 7) (20 3))))
      (expect (%window-sizes
               (make-window-tree-from-layout
                '(:split :horizontal (:leaf :scratch 0) (:leaf :scratch 0)) 20 10))
              :to-equal '((20 5) (20 5)))))

  (it
    "rejects a ratio outside the open interval from zero to one"
    (dolist (ratio '(0 1 -1/2 3/2 0.5 :half nil))
      (signals error
        (make-window-tree-from-layout
         (list :split :vertical '(:leaf :scratch 0) '(:leaf :scratch 0) ratio)
         20 10))))

  (cl-weave:it-property
      "every window keeps its minimum and the windows tile the area after any resize sequence"
      ((seed (cl-weave:gen-integer :min 1 :max 2147483647)))
    (let* ((state (sb-ext:seed-random-state seed))
           (tree (make-window-tree :scratch 40 20)))
      (flet ((pick () (let ((windows (window-tree-windows tree)))
                        (nth (random (length windows) state) windows))))
        (dotimes (step 14)
          (ecase (random 5 state)
            (0 (let ((window (pick))
                     (direction (if (zerop (random 2 state)) :horizontal :vertical)))
                 (when (and (< (length (window-tree-windows tree)) 5)
                            (>= (if (eq direction :horizontal)
                                    (window-height window)
                                    (window-width window))
                                4))
                   (window-split tree window direction))))
            (1 (window-enlarge tree (pick) :height (- (random 15 state) 7)))
            (2 (window-enlarge tree (pick) :width (- (random 15 state) 7)))
            (3 (window-tree-balance tree))
            (4 (window-tree-resize tree (+ 40 (random 40 state)) (+ 20 (random 20 state)))))
          (expect (%window-tiles-area-p tree) :to-be t)
          (dolist (window (window-tree-windows tree))
            (expect (>= (window-width window) 2) :to-be t)
            (expect (>= (window-height window) 2) :to-be t)))))))

(describe
  "window-tree-balance"
  (it
    "gives two windows an even share after they were resized"
    (let* ((tree (make-window-tree :scratch 20 11))
           (top (window-tree-selected-window tree))
           (bottom (window-split tree top :horizontal)))
      (window-enlarge tree top :height 3)
      (window-tree-balance tree)
      (expect (window-height top) :to-equal 6)
      (expect (window-height bottom) :to-equal 5)))

  (it
    "shares an axis evenly across nested splits in the same direction"
    (let* ((tree (make-window-tree :scratch 30 10))
           (first-window (window-tree-selected-window tree))
           (second-window (window-split tree first-window :vertical))
           (third-window (window-split tree second-window :vertical)))
      (window-enlarge tree first-window :width 8)
      (window-tree-balance tree)
      (expect (mapcar #'window-width (list first-window second-window third-window))
              :to-equal '(10 10 10))))

  (it
    "balances both axes of a mixed layout"
    (let* ((tree (make-window-tree :scratch 30 12))
           (top (window-tree-selected-window tree))
           (bottom (window-split tree top :horizontal))
           (bottom-right (window-split tree bottom :vertical)))
      (window-enlarge tree top :height 3)
      (window-enlarge tree bottom :width 5)
      (window-tree-balance tree)
      (expect (%window-sizes tree) :to-equal '((30 6) (15 6) (15 6)))
      (expect (window-height bottom-right) :to-equal 6))))
