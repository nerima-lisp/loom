(in-package #:loom/core/window-tree)

(defun %window-replace (node target replacement)
  "Return NODE with the subtree EQ to TARGET replaced by REPLACEMENT,
mutating WINDOW-SPLIT-NODE children in place as it descends."
  (cond
    ((eq node target) replacement)
    ((window-split-node-p node)
     (setf (window-split-node-children node)
           (mapcar (lambda (child) (%window-replace child target replacement))
                   (window-split-node-children node)))
     node)
    (t node)))

(defun %window-install-split (tree window direction buffer)
  "Replace WINDOW in TREE with an even split of WINDOW and a new window
showing BUFFER, select the new window, and return it."
  (let* ((x (window-leaf-x window)) (y (window-leaf-y window))
         (width (window-leaf-width window)) (height (window-leaf-height window))
         (leaf2 (make-window-leaf :buffer buffer))
         (split-node (make-window-split-node
                      :direction direction
                      :children (list window leaf2))))
    (%window-layout split-node x y width height)
    (setf (window-tree-root tree)
          (%window-replace (window-tree-root tree) window split-node)
          (window-tree-selected tree) leaf2)
    leaf2))

(defun window-split (tree window direction)
  "Split WINDOW (a leaf window of TREE) into two equal windows along DIRECTION,
which is :HORIZONTAL (stacking the two windows top/bottom, i.e. C-x 2) or
:VERTICAL (placing the two windows side by side, i.e. C-x 3). Both resulting
windows initially display the same buffer WINDOW displayed. Selection moves
  to the newly created window. Returns the newly created window."
  (let ((buffer (window-leaf-buffer window))
        (active (window-leaf-active-p (window-tree-selected tree)))
        (point (window-point-offset window)))
    (window-tree-deactivate tree)
    (let ((new (%window-install-split tree window direction buffer)))
      (window-set-point-offset new point)
      (when active (window-tree-activate tree))
      new)))

(defun %window-next-window (windows selected)
  (let ((position (position selected windows)))
    (nth (mod (1+ (or position 0)) (length windows)) windows)))

(defun window-select-next (tree)
  "Select the next window in TREE, cycling back to the first after the last."
  (let ((next (%window-next-window (%window-collect-leaves (window-tree-root tree))
                                   (window-tree-selected tree)))
        (active (window-leaf-active-p (window-tree-selected tree))))
    (window-tree-deactivate tree)
    (setf (window-tree-selected tree) next)
    (when active (window-tree-activate tree))
    next))

(defun window-buffer (window)
  "Return the buffer currently displayed in WINDOW."
  (window-leaf-buffer window))

(defun window-set-buffer (window buffer)
  "Display BUFFER in WINDOW, replacing the previously displayed buffer."
  (setf (window-leaf-buffer window) buffer
        (window-leaf-point-marker window) nil
        (window-leaf-scroll-line window) 0
        (window-leaf-scroll-column window) 0
        (window-leaf-scroll-sub-row window) 0)
  (%window-marker window)
  window)

(defun window-scroll-line (window)
  "Return WINDOW's zero-based first visible buffer line."
  (window-leaf-scroll-line window))

(defun (setf window-scroll-line) (line window)
  "Set WINDOW's zero-based first visible buffer LINE."
  (setf (window-leaf-scroll-line window) (max 0 line)))

(defun window-scroll-column (window)
  "Return WINDOW's leftmost visible screen column.

This counts terminal cells, not buffer characters, so it stays comparable
with the column a full-width character occupies."
  (window-leaf-scroll-column window))

(defun (setf window-scroll-column) (column window)
  "Set WINDOW's leftmost visible screen COLUMN."
  (setf (window-leaf-scroll-column window) (max 0 column)))

(defun window-scroll-sub-row (window)
  "Return which wrapped segment of WINDOW's scroll line is on its first row."
  (window-leaf-scroll-sub-row window))

(defun (setf window-scroll-sub-row) (row window)
  "Set which wrapped segment of WINDOW's scroll line is on its first ROW."
  (setf (window-leaf-scroll-sub-row window) (max 0 row)))

(defun window-tree-resize (tree width height)
  "Resize TREE to the given WIDTH and HEIGHT (terminal columns and rows,
typically in response to a terminal resize event), re-laying-out every
window in TREE proportionally. Returns TREE."
  (setf (window-tree-width tree) width
        (window-tree-height tree) height)
  (%window-layout (window-tree-root tree) 0 0 width height)
  tree)
