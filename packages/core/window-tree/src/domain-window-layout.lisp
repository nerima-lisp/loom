(in-package #:loom/core/window-tree)

(defun window-tree-layout (tree)
  "Return TREE's nested layout description.

The description is a list of (:LEAF BUFFER SCROLL-LINE) or
(:SPLIT DIRECTION CHILD-1 CHILD-2 [RATIO]) forms. RATIO is the first child's
share of the split as a rational, and is omitted when the split is even. It
contains domain values only; callers that persist it should replace BUFFER
objects with stable identifiers."
  (labels ((describe-node (node)
               (if (window-leaf-p node)
                   (list :leaf
                         (window-leaf-buffer node)
                         (window-leaf-scroll-line node))
                   (append
                    (list :split
                          (window-split-node-direction node)
                          (describe-node
                           (first (window-split-node-children node)))
                          (describe-node
                           (second (window-split-node-children node))))
                    (unless (= (window-split-node-ratio node) 1/2)
                      (list (window-split-node-ratio node)))))))
    (describe-node (window-tree-root tree))))

(defun %validate-layout-shape (layout kind length)
  (unless (= (length layout) length)
    (error "make-window-tree-from-layout: malformed ~A ~S" kind layout))
  layout)

(defun %make-window-leaf-from-layout (layout)
  (%validate-layout-shape layout :leaf 3)
  (make-window-leaf :buffer (second layout)
                    :scroll-line (max 0 (third layout))))

(defun %make-window-split-from-layout (layout)
  (unless (member (length layout) '(4 5))
    (error "make-window-tree-from-layout: malformed ~A ~S" :split layout))
  (let ((direction (second layout))
        (ratio (if (= (length layout) 5) (fifth layout) 1/2)))
    (unless (member direction '(:horizontal :vertical))
      (error "make-window-tree-from-layout: invalid direction ~S"
             direction))
    (unless (and (typep ratio 'rational) (< 0 ratio 1))
      (error "make-window-tree-from-layout: invalid ratio ~S" ratio))
    (make-window-split-node
     :direction direction
     :ratio ratio
     :children (list (%make-window-node-from-layout (third layout))
                     (%make-window-node-from-layout (fourth layout))))))

(defun %make-window-node-from-layout (layout)
  "Build a window node from WINDOW-TREE-LAYOUT's public description."
  (unless (listp layout)
    (error "make-window-tree-from-layout: malformed layout ~S" layout))
  (case (first layout)
    (:leaf (%make-window-leaf-from-layout layout))
    (:split (%make-window-split-from-layout layout))
    (otherwise
     (error "make-window-tree-from-layout: unknown node ~S" (first layout)))))

(defun make-window-tree-from-layout (layout width height &key (selected-index 0))
  "Create a window tree from a nested layout description.

LAYOUT uses (:LEAF BUFFER SCROLL-LINE) and (:SPLIT DIRECTION CHILD-1
CHILD-2 [RATIO]); a split without RATIO is even. SELECTED-INDEX selects a leaf in depth-first order and defaults to
zero. The input tree is fully built before the returned tree is laid out."
  (let* ((root (%make-window-node-from-layout layout))
         (windows (%window-collect-leaves root)))
    (unless (and (integerp selected-index)
                 (<= 0 selected-index)
                 (< selected-index (length windows)))
      (error "make-window-tree-from-layout: selected index ~S out of range"
             selected-index))
    (let ((tree (%make-window-tree :root root
                                   :selected (nth selected-index windows)
                                   :width width
                                   :height height)))
      (progn
        (%window-layout root 0 0 width height)
        (dolist (window windows) (%window-marker window))
        (window-tree-activate tree))
      tree)))

(defun window-tree-selected-index (tree)
  "Return the zero-based depth-first index of TREE's selected window."
  (or (position (window-tree-selected tree)
                (window-tree-windows tree))
      (error "window-tree-selected-index: selected window is not in tree")))

(defun window-tree-select-index (tree index)
  "Select the zero-based depth-first window INDEX in TREE and return TREE."
  (let ((window (nth index (window-tree-windows tree)))
        (active (window-leaf-active-p (window-tree-selected tree))))
    (unless window (error "window-tree-select-index: index ~S out of range" index))
    (window-tree-deactivate tree)
    (setf (window-tree-selected tree) window)
    (when active (window-tree-activate tree))
    tree))
