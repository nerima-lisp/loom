(in-package #:loom/test)

(defun %two-stacked-windows ()
  "Return the top and bottom windows of a split 80x24 test tree."
  (let* ((tree (editor-state-window-tree *editor-state*))
         (top (window-tree-selected-window tree)))
    (window-split tree top :horizontal)
    (window-tree-select-index tree 0)
    (values top (second (window-tree-windows tree)))))

(describe
  "window resize commands"
  (it
    "enlarge-window grows the selected window by one row, or by the prefix"
    (%with-minibuffer-state (minibuffer "hi")
      (multiple-value-bind (top bottom) (%two-stacked-windows)
        (loom/feature/window:enlarge-window)
        (expect (list (window-height top) (window-height bottom)) :to-equal '(13 11))
        (let ((loom/core/command:*current-prefix-argument* 4))
          (loom/feature/window:enlarge-window))
        (expect (list (window-height top) (window-height bottom)) :to-equal '(17 7))
        (let ((loom/core/command:*current-prefix-argument* -5))
          (loom/feature/window:enlarge-window))
        (expect (list (window-height top) (window-height bottom)) :to-equal '(12 12)))))

  (it
    "resizes the selected window when it is the lower one"
    (%with-minibuffer-state (minibuffer "hi")
      (multiple-value-bind (top bottom) (%two-stacked-windows)
        (window-tree-select-index (editor-state-window-tree *editor-state*) 1)
        (let ((loom/core/command:*current-prefix-argument* 3))
          (loom/feature/window:enlarge-window))
        (expect (list (window-height top) (window-height bottom)) :to-equal '(9 15)))))

  (it
    "the horizontal commands move a side-by-side split by columns"
    (%with-minibuffer-state (minibuffer "hi")
      (let* ((tree (editor-state-window-tree *editor-state*))
             (left (window-tree-selected-window tree))
             (right (window-split tree left :vertical)))
        (window-tree-select-index tree 0)
        (loom/feature/window:enlarge-window-horizontally)
        (expect (list (window-width left) (window-width right)) :to-equal '(41 39))
        (let ((loom/core/command:*current-prefix-argument* 10))
          (loom/feature/window:shrink-window-horizontally))
        (expect (list (window-width left) (window-width right)) :to-equal '(31 49))
        (expect (window-x right) :to-equal 31))))

  (it
    "stops at a window with one body row and one body column left"
    (%with-minibuffer-state (minibuffer "hi")
      (multiple-value-bind (top bottom) (%two-stacked-windows)
        (let ((loom/core/command:*current-prefix-argument* 100))
          (loom/feature/window:enlarge-window))
        (expect (list (window-height top) (window-height bottom)) :to-equal '(22 2))
        (loom/feature/window:enlarge-window)
        (expect (loom:minibuffer-message-string minibuffer) :to-equal "Cannot resize window"))))

  (it
    "reports a window that cannot be resized on that axis"
    (%with-minibuffer-state (minibuffer "hi")
      (loom/feature/window:enlarge-window)
      (expect (loom:minibuffer-message-string minibuffer) :to-equal "Cannot resize window")
      (let ((tree (editor-state-window-tree *editor-state*)))
        (window-split tree (window-tree-selected-window tree) :vertical)
        (loom/feature/window:enlarge-window)
        (expect (mapcar #'window-width (window-tree-windows tree)) :to-equal '(40 40)))))

  (it
    "balance-windows evens out resized windows"
    (%with-minibuffer-state (minibuffer "hi")
      (multiple-value-bind (top bottom) (%two-stacked-windows)
        (let ((loom/core/command:*current-prefix-argument* 6))
          (loom/feature/window:enlarge-window))
        (loom/feature/window:balance-windows)
        (expect (list (window-height top) (window-height bottom)) :to-equal '(12 12))))))
