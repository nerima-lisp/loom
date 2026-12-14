(in-package #:loom/core/window-tree)

(defun %window-ancestors (node target)
  "Return the (SPLIT . CHILD-INDEX) pairs leading from NODE to TARGET, root
first, or :NONE when TARGET is not below NODE."
  (cond
    ((eq node target) nil)
    ((window-leaf-p node) :none)
    (t (loop for child in (window-split-node-children node)
             for index from 0
             for path = (%window-ancestors child target)
             unless (eq path :none)
               do (return (cons (cons node index) path))
             finally (return :none)))))

(defun window-enlarge (tree window axis delta)
  "Grow WINDOW by DELTA cells along AXIS (:HEIGHT or :WIDTH), or shrink it when
DELTA is negative, by moving the nearest enclosing split on that axis.

Both sides of the split keep their minimum size, so the change is clamped. The
split's ratio is updated, which makes the new proportion survive a terminal
resize. Returns the number of cells the window actually grew, which is zero
when WINDOW has no enclosing split on AXIS or the sibling is already minimal."
  (let* ((direction (%window-axis-direction axis))
         (path (%window-ancestors (window-tree-root tree) window))
         (entry (and (listp path)
                     (find direction (reverse path)
                           :key (lambda (pair) (window-split-node-direction (car pair)))))))
    (if (null entry)
        0
        (destructuring-bind (node . index) entry
          (let* ((children (window-split-node-children node))
                 (mine (nth index children))
                 (other (nth (- 1 index) children))
                 (current (%window-extent mine axis))
                 (total (+ current (%window-extent other axis)))
                 (min-mine (%window-min-size mine axis))
                 (min-other (%window-min-size other axis)))
            (if (< total (+ min-mine min-other))
                0
                (let ((size (max min-mine (min (+ current delta) (- total min-other)))))
                  (setf (window-split-node-ratio node)
                        (/ (if (zerop index) size (- total size)) total))
                  (%window-layout (window-tree-root tree) 0 0
                                  (window-tree-width tree) (window-tree-height tree))
                  (- size current))))))))

(defun %window-balance-weight (node direction)
  "Return how many equal slots NODE needs along DIRECTION's axis."
  (cond
    ((window-leaf-p node) 1)
    (t (let ((first-weight (%window-balance-weight (first (window-split-node-children node)) direction))
             (second-weight (%window-balance-weight (second (window-split-node-children node)) direction)))
         (if (eq (window-split-node-direction node) direction)
             (+ first-weight second-weight)
             (max first-weight second-weight))))))

(defun %window-balance-node (node)
  (when (window-split-node-p node)
    (let* ((direction (window-split-node-direction node))
           (first-child (first (window-split-node-children node)))
           (second-child (second (window-split-node-children node)))
           (first-weight (%window-balance-weight first-child direction))
           (second-weight (%window-balance-weight second-child direction)))
      (setf (window-split-node-ratio node)
            (/ first-weight (+ first-weight second-weight)))
      (%window-balance-node first-child)
      (%window-balance-node second-child))))

(defun window-tree-balance (tree)
  "Give every window in TREE the same share of its axis, as far as whole
cells allow, and return TREE. Nested splits on one axis share it evenly."
  (%window-balance-node (window-tree-root tree))
  (%window-layout (window-tree-root tree) 0 0
                  (window-tree-width tree) (window-tree-height tree))
  tree)
