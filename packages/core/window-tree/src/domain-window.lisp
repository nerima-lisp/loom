(in-package #:loom/core/window-tree)


(defstruct window-leaf
  buffer
  x
  y
  width
  height
  (scroll-line 0)
  (scroll-column 0)
  (scroll-sub-row 0)
  (point-marker nil)
  (active-p nil))

(defstruct window-split-node
  direction
  children
  (ratio 1/2))

(defstruct (window-tree (:constructor %make-window-tree))
  root
  selected
  width
  height)
(progn
  (defun %window-marker (window)
    (let ((buffer (window-leaf-buffer window)))
      (when (loom/core/buffer:buffer-p buffer)
        (or (window-leaf-point-marker window)
            (setf (window-leaf-point-marker window)
                  (loom/core/buffer:make-buffer-marker
                   buffer (loom/core/buffer:buffer-point-offset buffer)))))))
  (defun window-point-offset (window)
    "Return WINDOW point as a buffer offset."
    (let ((marker (%window-marker window)) (buffer (window-leaf-buffer window)))
      (if marker
          (if (window-leaf-active-p window)
              (loom/core/buffer:buffer-point-offset buffer)
              (loom/core/buffer:buffer-marker-offset marker))
          0)))
  (defun window-set-point-offset (window offset)
    "Set WINDOW point to OFFSET."
    (let ((marker (%window-marker window)))
      (when marker
        (setf (loom/core/buffer:buffer-marker-offset marker) offset)
        (when (window-leaf-active-p window)
          (loom/core/buffer:buffer-set-point-offset (window-leaf-buffer window) offset))))
    window)
  (defun window-tree-deactivate (tree)
    "Save the selected window point when TREE loses focus."
    (let ((window (window-tree-selected tree)))
      (when (window-leaf-active-p window)
        (let ((marker (%window-marker window)))
          (when marker
            (setf (loom/core/buffer:buffer-marker-offset marker)
                  (loom/core/buffer:buffer-point-offset (window-leaf-buffer window)))))
        (setf (window-leaf-active-p window) nil)))
    tree)
  (defun window-tree-activate (tree)
    "Restore the selected window point when TREE gains focus."
    (let* ((window (window-tree-selected tree)) (marker (%window-marker window)))
      (when marker
        (loom/core/buffer:buffer-set-point-offset
         (window-leaf-buffer window) (loom/core/buffer:buffer-marker-offset marker)))
      (setf (window-leaf-active-p window) t))
    tree))

(defgeneric make-window-tree (initial-buffer width height)
  (:documentation
   "Create and return a new window tree containing a single window that
displays INITIAL-BUFFER and occupies the entire WIDTH by HEIGHT area (in
terminal columns and rows). That single window is initially selected.")
  (:method (initial-buffer width height)
    (let ((leaf (make-window-leaf :buffer initial-buffer
                                   :x 0 :y 0 :width width :height height)))
      (progn
        (setf (window-leaf-active-p leaf) t)
        (%window-marker leaf)
        (%make-window-tree :root leaf :selected leaf :width width :height height)))))

(defgeneric window-tree-windows (tree)
  (:documentation
   "Return a list of every leaf window in TREE, in a stable, implementation-
defined order.")
  (:method (tree)
    (%window-collect-leaves (window-tree-root tree))))

(defgeneric window-tree-selected-window (tree)
  (:documentation "Return TREE's currently selected (focused) window.")
  (:method (tree)
    (window-tree-selected tree)))
