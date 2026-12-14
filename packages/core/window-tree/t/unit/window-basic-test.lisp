(in-package #:loom/test)

(describe
  "make-window-tree"
  (it
    "creates a single selected window filling the whole area"
    (let* ((tree (make-window-tree :scratch 10 10))
           (window (window-tree-selected-window tree)))
      (expect (window-tree-windows tree) :to-have-length 1)
      (expect (first (window-tree-windows tree)) :to-be window)
      (expect (window-buffer window) :to-be :scratch)
      (expect (window-x window) :to-equal 0)
      (expect (window-y window) :to-equal 0)
      (expect (window-width window) :to-equal 10)
      (expect (window-height window) :to-equal 10))))

(describe
  "window-split"
  (it
    "splits :vertical side by side, giving the extra column to the first child"
    (let* ((tree (make-window-tree :scratch 10 10))
           (original (window-tree-selected-window tree))
           (new-window (window-split tree original :vertical)))
      (expect (window-tree-windows tree) :to-have-length 2)
      (expect (window-tree-selected-window tree) :to-be new-window)
      (expect (window-buffer new-window) :to-be :scratch)
      (expect (window-x original) :to-equal 0)
      (expect (window-width original) :to-equal 5)
      (expect (window-height original) :to-equal 10)
      (expect (window-x new-window) :to-equal 5)
      (expect (window-width new-window) :to-equal 5)
      (expect (window-height new-window) :to-equal 10)))

  (it
    "splits :horizontal top/bottom, giving the extra row to the first child"
    (let* ((tree (make-window-tree :scratch 8 7))
           (original (window-tree-selected-window tree))
           (new-window (window-split tree original :horizontal)))
      (expect (window-y original) :to-equal 0)
      (expect (window-height original) :to-equal 4)
      (expect (window-width original) :to-equal 8)
      (expect (window-y new-window) :to-equal 4)
      (expect (window-height new-window) :to-equal 3)
      (expect (window-width new-window) :to-equal 8)))

  (it
    "splits a second time, replacing a leaf nested under an existing split node"
    (let* ((tree (make-window-tree :scratch 20 10))
           (original (window-tree-selected-window tree))
           (second (window-split tree original :vertical))
           (third (window-split tree second :horizontal)))
      (expect (window-tree-windows tree) :to-have-length 3)
      (expect (window-tree-selected-window tree) :to-be third)
      (expect (window-buffer third) :to-be :scratch))))

(describe
  "window geometry properties"
  (cl-weave:it-property
      "preserves the requested bounds when splitting vertically"
      ((width (cl-weave:gen-integer :min 2 :max 40))
       (height (cl-weave:gen-integer :min 1 :max 20)))
    (let* ((tree (make-window-tree :scratch width height))
           (original (window-tree-selected-window tree))
           (new-window (window-split tree original :vertical)))
      (expect (+ (window-width original) (window-width new-window))
              :to-equal width)
      (expect (window-height original) :to-equal height)
      (expect (window-height new-window) :to-equal height)
      (expect (+ (window-x original) (window-width original))
              :to-equal (window-x new-window)))))

(describe
  "window-select-next"
  (it
    "cycles through windows and wraps back to the first"
    (let* ((tree (make-window-tree :scratch 10 10))
           (first-window (window-tree-selected-window tree)))
      (window-split tree first-window :vertical)
      (let ((back-to-first (window-select-next tree)))
        (expect back-to-first :to-be first-window)
        (expect (window-tree-selected-window tree) :to-be first-window))))
  (it "keeps the other window point through edits, undo, and redo"
    (let* ((buffer (loom/core/buffer:make-buffer :initial-content "abcde"))
           (tree (make-window-tree buffer 20 10))
           (upper (window-tree-selected-window tree)))
      (loom/core/buffer:buffer-set-point-offset buffer 3)
      (window-split tree upper :horizontal)
      (window-select-next tree)
      (loom/core/buffer:buffer-set-point-offset buffer 0)
      (loom/core/buffer:buffer-insert-string buffer "x")
      (loom/core/buffer:buffer-record-undo-boundary buffer)
      (loom/core/buffer:buffer-delete-region buffer 0 0 0 2)
      (window-select-next tree)
      (expect (loom/core/buffer:buffer-point-offset buffer) :to-equal 2)
      (window-select-next tree)
      (loom/core/buffer:buffer-undo buffer)
      (window-select-next tree)
      (expect (loom/core/buffer:buffer-point-offset buffer) :to-equal 4)
      (window-select-next tree)
      (loom/core/buffer:buffer-redo buffer)
      (window-select-next tree)
      (expect (loom/core/buffer:buffer-point-offset buffer) :to-equal 2))))

(describe
  "window-set-buffer"
  (it
    "replaces the displayed buffer and leaves selection unchanged"
    (let* ((tree (make-window-tree :scratch 10 10))
           (window (window-tree-selected-window tree)))
      (expect (window-set-buffer window :other) :to-be window)
      (expect (window-buffer window) :to-be :other)
      (expect (window-tree-selected-window tree) :to-be window))))

(describe
  "window-tree-resize"
  (it
    "re-lays-out every window proportionally to the new size"
    (let* ((tree (make-window-tree :scratch 10 10))
           (left (window-tree-selected-window tree))
           (right (window-split tree left :vertical)))
      (expect (window-tree-resize tree 20 10) :to-be tree)
      (expect (window-x left) :to-equal 0)
      (expect (window-width left) :to-equal 10)
      (expect (window-x right) :to-equal 10)
      (expect (window-width right) :to-equal 10)
      (expect (window-height left) :to-equal 10)
      (expect (window-height right) :to-equal 10)))

  (it
    "recurses into a nested split node, not just a flat two-window split"
    (let* ((tree (make-window-tree :scratch 20 10))
           (left (window-tree-selected-window tree))
           (right (window-split tree left :vertical))
           (bottom (window-split tree right :horizontal)))
      (expect (window-tree-resize tree 20 10) :to-be tree)
      (expect (window-x left) :to-equal 0)
      (expect (window-width left) :to-equal 10)
      (expect (window-height left) :to-equal 10)
      (expect (window-x right) :to-equal 10)
      (expect (window-y right) :to-equal 0)
      (expect (window-width right) :to-equal 10)
      (expect (window-height right) :to-equal 5)
      (expect (window-x bottom) :to-equal 10)
      (expect (window-y bottom) :to-equal 5)
      (expect (window-width bottom) :to-equal 10)
      (expect (window-height bottom) :to-equal 5))))
