(in-package #:loom/core/window-tree)

(defun %window-first-leaf (node)
  "Return the first leaf below NODE in depth-first order."
  (loop
    (when (window-leaf-p node)
      (return node))
    (setf node (first (window-split-node-children node)))))

(defun %window-delete-child (node target)
  (let* ((children (window-split-node-children node))
         (first-child (first children))
         (second-child (second children)))
    (cond
      ((eq first-child target) (values second-child t))
      ((eq second-child target) (values first-child t))
      (t (values nil nil)))))

(defun %window-delete-from-subtree (node target child-index)
  (let ((children (window-split-node-children node)))
    (multiple-value-bind (new-child deleted)
        (%window-delete-node (nth child-index children) target)
      (when deleted
        (setf (nth child-index children) new-child))
      (values node deleted))))

(defun %window-delete-node (node target)
  "Return NODE with TARGET removed, plus whether TARGET was found."
  (if (window-leaf-p node)
      (values node nil)
      (multiple-value-bind (replacement deleted)
          (%window-delete-child node target)
        (if deleted
            (values replacement t)
            (multiple-value-bind (new-node deleted-in-first)
                (%window-delete-from-subtree node target 0)
              (if deleted-in-first
                  (values new-node t)
                  (%window-delete-from-subtree node target 1)))))))

(defun %window-selection-after-deletion (selected deleted-window new-root)
  (if (eq selected deleted-window)
      (%window-first-leaf new-root)
      selected))

(defun %window-reflow-after-deletion (tree new-root selected window)
  (let ((active (window-leaf-active-p selected)))
    (window-tree-deactivate tree)
    (setf (window-tree-root tree) new-root
          (window-tree-selected tree)
          (%window-selection-after-deletion selected window new-root))
    (when active (window-tree-activate tree)))
  (%window-layout new-root 0 0 (window-tree-width tree) (window-tree-height tree)))

(defun window-delete (tree window)
  "Delete WINDOW from TREE when another window remains. Returns the
selected window after the deletion; deleting the sole window is a no-op."
  (let ((selected (window-tree-selected tree)))
    (when (> (length (window-tree-windows tree)) 1)
      (multiple-value-bind (new-root deleted)
        (%window-delete-node (window-tree-root tree) window)
        (when deleted
          (%window-reflow-after-deletion tree new-root selected window))))
    (window-tree-selected tree)))

(defun window-delete-other-windows (tree window)
  "Delete every window in TREE except WINDOW and return WINDOW."
  (let ((active (window-leaf-active-p (window-tree-selected tree))))
    (window-tree-deactivate tree)
    (setf (window-tree-root tree) window
          (window-tree-selected tree) window)
    (when active (window-tree-activate tree)))
  (%window-layout window 0 0 (window-tree-width tree) (window-tree-height tree))
  window)
