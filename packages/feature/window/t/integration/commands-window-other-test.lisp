(in-package #:loom/test)

(defun %numbered-lines (count)
  (format nil "~{~A~^~%~}" (loop for i below count collect (format nil "line~D" i))))

(describe
  "other-window commands"
  (it
    "switch-to-buffer-other-window splits a lone window and shows the buffer in the new one"
    (%with-minibuffer-state (minibuffer "selected"
                             (tree (editor-state-window-tree *editor-state*))
                             (original (window-tree-selected-window tree))
                             (other (make-buffer :name "other.txt" :initial-content "other")))
      (%register-test-buffer *editor-state* other)
      (loom/feature/window:switch-to-buffer-other-window)
      (expect (window-tree-windows tree) :to-have-length 1)
      (funcall (loom/core/minibuffer::%minibuffer-on-confirm minibuffer) "other.txt")
      (expect (window-tree-windows tree) :to-have-length 2)
      (expect (window-tree-selected-window tree) :not :to-be original)
      (expect (buffer-name (window-buffer (window-tree-selected-window tree)))
              :to-equal "other.txt")
      (expect (window-buffer original) :not :to-be other)))

  (it
    "switch-to-buffer-other-window uses the next window when there are two"
    (%with-minibuffer-state (minibuffer "selected"
                             (tree (editor-state-window-tree *editor-state*))
                             (other (make-buffer :name "other.txt" :initial-content "other")))
      (%register-test-buffer *editor-state* other)
      (window-split tree (window-tree-selected-window tree) :horizontal)
      (window-tree-select-index tree 0)
      (loom/feature/window:switch-to-buffer-other-window)
      (funcall (loom/core/minibuffer::%minibuffer-on-confirm minibuffer) "other.txt")
      (expect (window-tree-windows tree) :to-have-length 2)
      (expect (window-tree-selected-index tree) :to-equal 1)
      (expect (buffer-name (window-buffer (second (window-tree-windows tree))))
              :to-equal "other.txt")))

  (it
    "switch-to-buffer-other-window leaves the windows alone for an unknown name or a cancel"
    (%with-minibuffer-state (minibuffer "selected"
                             (tree (editor-state-window-tree *editor-state*)))
      (loom/feature/window:switch-to-buffer-other-window)
      (funcall (loom/core/minibuffer::%minibuffer-on-confirm minibuffer) "nope.txt")
      (expect (loom:minibuffer-message-string minibuffer) :to-equal "No such buffer: nope.txt")
      (loom/feature/window:switch-to-buffer-other-window)
      (minibuffer-handle-key minibuffer (%special-key :control-g))
      (expect (loom:minibuffer-message-string minibuffer) :to-equal "Quit")
      (expect (window-tree-windows tree) :to-have-length 1)))

  (it
    "find-file-other-window opens the file in the other window and keeps the first buffer"
    (let ((directory (uiop:ensure-directory-pathname
                      (merge-pathnames (format nil "loom-win-~D/" (random 1000000))
                                       (uiop:temporary-directory)))))
      (ensure-directories-exist directory)
      (let ((path (merge-pathnames "note.txt" directory)))
        (with-open-file (stream path :direction :output :if-exists :supersede)
          (write-string "from disk" stream))
        (unwind-protect
             (%with-minibuffer-state (minibuffer "selected"
                                      (tree (editor-state-window-tree *editor-state*))
                                      (original (window-tree-selected-window tree)))
               (loom/feature/window:find-file-other-window)
               (funcall (loom/core/minibuffer::%minibuffer-on-confirm minibuffer)
                        (namestring path))
               (expect (window-tree-windows tree) :to-have-length 2)
               (expect (window-tree-selected-window tree) :not :to-be original)
               (expect (buffer-text (window-buffer (window-tree-selected-window tree)))
                       :to-equal "from disk")
               (expect (buffer-text (window-buffer original)) :to-equal "selected"))
          (uiop:delete-directory-tree directory :validate t :if-does-not-exist :ignore)))))

  (it
    "find-file-other-window cancelled does not split"
    (%with-minibuffer-state (minibuffer "selected"
                             (tree (editor-state-window-tree *editor-state*)))
      (loom/feature/window:find-file-other-window)
      (minibuffer-handle-key minibuffer (%special-key :control-g))
      (expect (window-tree-windows tree) :to-have-length 1)))

  (it
    "scroll-other-window scrolls the next window and moves only that window's point"
    (%with-minibuffer-state (minibuffer (%numbered-lines 100)
                             (tree (editor-state-window-tree *editor-state*))
                             (buffer (%selected-test-buffer)))
      (let* ((top (window-tree-selected-window tree))
             (bottom (window-split tree top :horizontal)))
        (expect (window-tree-selected-window tree) :to-be bottom)
        (loom/feature/window:scroll-other-window)
        (expect (window-scroll-line top) :to-equal 11)
        (expect (window-scroll-line bottom) :to-equal 0)
        (expect (loom/core/buffer:buffer-offset-position
                 buffer (window-point-offset top))
                :to-satisfy (lambda (position)
                              (= (loom/core/buffer:buffer-position-line position) 11)))
        (expect (buffer-point-line buffer) :to-equal 0)
        (let ((loom/core/command:*current-prefix-argument* 2))
          (loom/feature/window:scroll-other-window))
        (expect (window-scroll-line top) :to-equal 33)
        (let ((loom/core/command:*current-prefix-argument* -1))
          (loom/feature/window:scroll-other-window))
        (expect (window-scroll-line top) :to-equal 22))))

  (it
    "scroll-other-window with a lone window only reports it"
    (%with-minibuffer-state (minibuffer (%numbered-lines 100)
                             (tree (editor-state-window-tree *editor-state*)))
      (loom/feature/window:scroll-other-window)
      (expect (loom:minibuffer-message-string minibuffer) :to-equal "No other window")
      (expect (window-scroll-line (window-tree-selected-window tree)) :to-equal 0))))
