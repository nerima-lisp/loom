(in-package #:loom/test)

(describe
  "matching-parenthesis layout drawing"
  (it
    "marks both the adjacent parenthesis and its matching partner"
    (let* ((state (%fresh-layout-state :content "(abc)" :width 8 :height 2))
           (window (%layout-window state))
           (buffer (window-buffer window)))
      (buffer-set-point buffer 0 0)
      (loom::%layout-draw-matching-paren
       (editor-state-renderer state) window 0)
      (let ((screen (%layout-screen state)))
        (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 0 0))
                :to-equal '(:bold (:fg 236) (:bg 141)))
        (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 4 0))
                :to-equal '(:bold (:fg 236) (:bg 141))))))
  (it
    "skips full-text matching work at EOF and ordinary characters"
    (let* ((state (%fresh-layout-state
                   :content (format nil "plain~%") :width 8 :height 2))
           (buffer (window-buffer (%layout-window state)))
           (visible-text-symbol
             (find-symbol "BUFFER-VISIBLE-TEXT" "LOOM/CORE/BUFFER"))
           (point-offset-symbol
             (find-symbol "BUFFER-POINT-OFFSET" "LOOM/CORE/BUFFER"))
           (matcher-symbol (find-symbol "%MATCHING-PAREN-OFFSET" "LOOM"))
           (original-visible-text (symbol-function visible-text-symbol))
           (original-point-offset (symbol-function point-offset-symbol))
           (original-matcher (symbol-function matcher-symbol))
           (visible-text-calls 0)
           (point-offset-calls 0)
           (matcher-calls 0))
      (unwind-protect
           (progn
             (setf (symbol-function visible-text-symbol)
                   (lambda (target)
                     (incf visible-text-calls)
                     (funcall original-visible-text target))
                   (symbol-function point-offset-symbol)
                   (lambda (target)
                     (incf point-offset-calls)
                     (funcall original-point-offset target))
                   (symbol-function matcher-symbol)
                   (lambda (&rest arguments)
                     (incf matcher-calls)
                     (apply original-matcher arguments)))
             (dolist (position (list (list 1 0) (list 0 2)))
               (buffer-set-point buffer (first position) (second position))
               (loom::compose-frame state))
             (expect (list visible-text-calls point-offset-calls matcher-calls)
                     :to-equal (list 0 0 0))
             (buffer-narrow-to-region buffer 0 1 0 5)
             (buffer-set-point buffer 0 2)
             (loom::compose-frame state)
             (expect (list (plusp visible-text-calls)
                           (plusp point-offset-calls)
                           matcher-calls)
                     :to-equal (list t t 1)))
        (setf (symbol-function visible-text-symbol) original-visible-text
              (symbol-function point-offset-symbol) original-point-offset
              (symbol-function matcher-symbol) original-matcher))))
  (it
    "handles a point row beyond the visible buffer lines"
    (let* ((state (%fresh-layout-state :content "plain" :width 8 :height 2))
           (buffer (window-buffer (%layout-window state))))
      (expect (buffer-visible-line-count buffer) :to-equal 1)
      (setf (loom/core/buffer::%buffer-point-line buffer) 1)
      (expect
        (progn
          (loom/core/buffer:with-buffer-visible-line-index-cache
            (loom::%layout-draw-matching-paren
             (editor-state-renderer state) (%layout-window state) 0))
          :completed)
        :to-equal :completed))))

(describe
  "active region layout drawing"
  (it
    "highlights a single-line region without touching the mode line"
    (let* ((state (%fresh-layout-state :content "hello" :width 8 :height 4))
           (window (%layout-window state))
           (buffer (window-buffer window)))
      (buffer-set-mark buffer 0 1)
      (buffer-set-point buffer 0 4)
      (loom::compose-frame state)
      (let ((screen (%layout-screen state)))
        (dolist (column '(1 2 3))
          (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen column 0))
                  :to-equal '((:fg 255) (:bg 239))))
        (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 0 2))
                :to-equal '(:reverse)))))

  (it
    "highlights each logical line of a multiline region"
    (let* ((state (%fresh-layout-state
                   :content (format nil "one~%two~%three")
                   :width 8 :height 6))
           (window (%layout-window state))
           (buffer (window-buffer window)))
      (buffer-set-mark buffer 0 1)
      (buffer-set-point buffer 2 2)
      (loom::compose-frame state)
      (let ((screen (%layout-screen state)))
        (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 1 0))
                :to-equal '((:fg 255) (:bg 239)))
        (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 0 1))
                :to-equal '((:fg 255) (:bg 239)))
        (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 1 2))
                :to-equal '((:fg 255) (:bg 239)))
        (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 2 2))
                :to-be nil))))

  (it
    "does not draw an empty region"
    (let* ((state (%fresh-layout-state :content "hello" :width 8 :height 4))
           (window (%layout-window state))
           (buffer (window-buffer window)))
      (buffer-set-mark buffer 0 2)
      (buffer-set-point buffer 0 2)
      (loom::compose-frame state)
      (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell (%layout-screen state) 2 0))
              :to-be nil)))

  (it
    "keeps a region highlight aligned at a full-width horizontal scroll boundary"
    (let* ((state (%fresh-layout-state :content "あい" :width 4 :height 3))
           (window (%layout-window state))
           (buffer (window-buffer window)))
      (buffer-set-truncate-lines buffer t)
      (buffer-set-mark buffer 0 1)
      (buffer-set-point buffer 0 2)
      (setf (window-scroll-column window) 1)
      (loom::compose-frame state)
      (let ((screen (%layout-screen state)))
        (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 0 0))
                :to-be nil)
        (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 1 0))
                :to-equal '((:fg 255) (:bg 239)))))))

(describe
  "LSP diagnostic layout drawing"
  (it
    "draws a diagnostic range and lets the region remain visible over overlap"
    (let* ((state (%fresh-layout-state :content "hello"
                                        :width 8 :height 4
                                        :additional-slices (list :feature/lsp)))
           (window (%layout-window state))
           (buffer (make-buffer :name "main.nix"
                                :path "/tmp/main.nix"
                                :initial-content "hello"))
           (diagnostic
             (make-lsp-diagnostic
              (make-lsp-range (make-lsp-position 0 1)
                              (make-lsp-position 0 4))
              "bad" :severity 1))
           (session
             (%layout-install-diagnostics
              state buffer (list diagnostic))))
      (unwind-protect
           (progn
             (window-set-buffer window buffer)
             (buffer-set-mark buffer 0 0)
             (buffer-set-point buffer 0 2)
             (let ((*editor-state* state))
               (loom::compose-frame state))
             (let ((screen (%layout-screen state)))
               (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 1 0))
                       :to-equal '((:fg 255) (:bg 239)))
               (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 2 0))
                       :to-equal '((:fg 255) (:bg 239)))
               (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 3 0))
                       :to-equal '(:underline)))))
        (lsp-session-stop session)))

  (it
    "maps a diagnostic range to absolute buffer offsets once"
    (let* ((buffer (make-buffer :name "main.nix"
                                :path "/tmp/main.nix"
                                :initial-content (format nil "one~%two")))
           (diagnostic
             (make-lsp-diagnostic
              (make-lsp-range (make-lsp-position 1 1)
                              (make-lsp-position 1 2))
              "bad")))
      (let ((span (loom::%layout-lsp-diagnostic-span buffer diagnostic)))
        (expect (list (buffer-span-start span) (buffer-span-end span))
                :to-equal '(5 6)))))
  (it
    "clips the diagnostic summary at the window edge"
    (let* ((state (%fresh-layout-state :width 14 :height 4 :renderer-width 20
                                       :additional-slices (list :feature/lsp)))
           (window (%layout-window state))
           (buffer (make-buffer :name "main.nix" :path "/tmp/main.nix" :initial-content "alpha"))
           (diagnostic (make-lsp-diagnostic
                        (make-lsp-range (make-lsp-position 0 0) (make-lsp-position 0 5))
                        "first error" :severity 1))
           (session (%layout-install-diagnostics state buffer (list diagnostic))))
      (unwind-protect
           (progn
             (window-set-buffer window buffer)
             (let ((*editor-state* state))
               (loom::%layout-draw-diagnostics (editor-state-renderer state) window 0))
             (let ((row (cl-tty-kit:screen-row-string (%layout-screen state) 0)))
               (expect (subseq row 7 14) :to-equal "first e")
               (expect (subseq row 14 20) :to-equal "      ")))
        (lsp-session-stop session))))

  (it
    "maps UTF-16 diagnostic positions after a supplementary character"
    (let* ((buffer (make-buffer :name "main.nix"
                                :initial-content
                                (format nil "~Cab" (code-char #x1f600))))
           (diagnostic
             (make-lsp-diagnostic
              (make-lsp-range (make-lsp-position 0 2)
                              (make-lsp-position 0 3))
              "bad"))
           (span (loom::%layout-lsp-diagnostic-span buffer diagnostic)))
      (expect (list (buffer-span-start span) (buffer-span-end span))
              :to-equal '(1 2))))

  (it
    "clips diagnostics to the visible range and follows horizontal scroll"
    (let* ((state (%fresh-layout-state :content "0123456789"
                                        :width 5 :height 3
                                        :additional-slices (list :feature/lsp)))
           (window (%layout-window state))
           (buffer (make-buffer :name "main.nix"
                                :path "/tmp/main.nix"
                                :initial-content "0123456789"))
           (diagnostic
             (make-lsp-diagnostic
              (make-lsp-range (make-lsp-position 0 6)
                              (make-lsp-position 0 8))
              "bad" :severity 1))
           (session (%layout-install-diagnostics state buffer (list diagnostic))))
      (unwind-protect
           (progn
             (window-set-buffer window buffer)
             (buffer-set-truncate-lines buffer t)
             (buffer-set-point buffer 0 8)
             (setf (window-scroll-column window) 4)
             (let ((*editor-state* state))
               (loom::compose-frame state))
             (let ((screen (%layout-screen state)))
               (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 2 0))
                       :to-equal '(:underline))
               (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 3 0))
                       :to-equal '(:underline)))))
        (lsp-session-stop session)))

  (it
    "does not draw diagnostics outside a narrowed buffer"
    (let* ((state (%fresh-layout-state :content (format nil "first~%second")
                                        :width 12 :height 4
                                        :additional-slices (list :feature/lsp)))
           (window (%layout-window state))
           (buffer (make-buffer :name "main.nix"
                                :path "/tmp/main.nix"
                                :initial-content (format nil "first~%second")))
           (diagnostic
             (make-lsp-diagnostic
              (make-lsp-range (make-lsp-position 1 0)
                              (make-lsp-position 1 3))
              "bad" :severity 1))
           (session (%layout-install-diagnostics state buffer (list diagnostic))))
      (unwind-protect
           (progn
             (window-set-buffer window buffer)
             (buffer-narrow-to-region buffer 0 0 0 5)
             (let ((*editor-state* state))
               (loom::compose-frame state))
             (expect (cl-tty-kit:cell-style
                      (cl-tty-kit:screen-cell (%layout-screen state) 0 0))
                     :to-be nil))
        (lsp-session-stop session))))

  )

(describe
  "%layout-path-label"
  (it
    "returns a pathname's last path component"
    (expect (loom::%layout-path-label #P"/root/sub/a.txt") :to-equal "a.txt"))
  (it
    "returns a directory pathname's last component without a trailing slash"
    (expect (loom::%layout-path-label #P"/root/sub/") :to-equal "sub")))

(describe
  "wrapped layout coordinate helpers"
  (it
    "counts rows across wrapped logical lines and enforces its limit"
    (let* ((renderer (make-loom-renderer 3 4))
           (buffer (make-buffer :initial-content (format nil "abcdef~%xy"))))
      (expect (loom::%layout-segment-count renderer buffer 0 3)
              :to-equal 2)
      (expect (loom::%layout-rows-between renderer buffer 3 0 0 1 0 2)
              :to-equal 2)
      (expect (loom::%layout-rows-between renderer buffer 3 0 0 1 0 1)
              :to-be nil)))
  (it
    "returns no distance when the target precedes the origin"
    (let* ((renderer (make-loom-renderer 3 4))
           (buffer (make-buffer :initial-content "abcdef")))
      (expect (loom::%layout-rows-between renderer buffer 3 1 0 0 0 2)
              :to-be nil)
      (expect (loom::%layout-rows-between renderer buffer 3 0 1 0 0 2)
              :to-be nil)))
  (it
    "moves backward across wrapped segments and stops at buffer origin"
    (let* ((renderer (make-loom-renderer 3 4))
           (buffer (make-buffer :initial-content (format nil "abcdef~%xy"))))
      (multiple-value-bind (line row)
          (loom::%layout-row-back renderer buffer 3 1 0 1)
        (expect (list line row) :to-equal '(0 1)))
      (multiple-value-bind (line row)
          (loom::%layout-row-back renderer buffer 3 0 0 5)
        (expect (list line row) :to-equal '(0 0))))))

(describe
  "completion popup row preparation"
  (it
    "keeps the selected item centered when the candidate list is taller than the popup"
    (let ((completion
            (loom::make-editor-completion
             (make-buffer) 0 0
             (loop for index below 10 collect (cons (format nil "item-~D" index)
                                                    (format nil "text-~D" index))))) )
      (setf (loom::%editor-completion-index completion) 6)
      (multiple-value-bind (rows selected)
          (loom::%layout-completion-rows (make-loom-renderer 80 10) completion)
        (expect rows :to-equal '("item-2" "item-3" "item-4" "item-5"
                                 "item-6" "item-7" "item-8" "item-9"))
        (expect selected :to-equal 4))))
  (it
    "limits short labels to the popup width and reports their local selection"
    (let ((completion
            (loom::make-editor-completion
             (make-buffer) 0 0
             (list (cons "short" "short")
                   (cons "a-very-long-completion-label" "text")))))
      (setf (loom::%editor-completion-index completion) 1)
      (multiple-value-bind (rows selected)
          (loom::%layout-completion-rows (make-loom-renderer 80 10) completion)
        (expect rows :to-equal '("short" "a-very-long-completion-label"))
        (expect selected :to-equal 1))))
  (it
    "places the completion popup below the anchor when there is room"
    (let* ((state (%fresh-layout-state :height 12 :renderer-height 12))
           (window (%layout-window state))
           (completion (loom::make-editor-completion
                        (window-buffer window) 0 0
                        (list (cons "one" "one")))))
      (multiple-value-bind (column row)
          (loom::%layout-completion-origin
           (editor-state-renderer state) window completion 12)
        (expect (list column row) :to-equal '(0 1)))))
  (it
    "places the completion popup above the anchor when below is full"
    (let* ((state (%fresh-layout-state :height 12 :renderer-height 12))
           (window (%layout-window state))
           (completion (loom::make-editor-completion
                        (window-buffer window) 11 0
                        (list (cons "one" "one")))))
      (multiple-value-bind (column row)
          (loom::%layout-completion-origin
           (editor-state-renderer state) window completion 12)
        (expect (list column row) :to-equal '(0 10)))))
  (it
    "returns no origin when the popup fits neither above nor below"
    (let* ((state (%fresh-layout-state :height 6 :renderer-height 6))
           (window (%layout-window state))
           (completion (loom::make-editor-completion
                        (window-buffer window) 3 0
                        (loop for index below 8
                              collect (cons (format nil "item-~D" index)
                                            "text")))))
      (expect (loom::%layout-completion-origin
               (editor-state-renderer state) window completion 6)
              :to-be nil)))
  (it
    "returns no origin when the completion anchor is below the window"
    (let* ((state (%fresh-layout-state :height 6 :renderer-height 6))
           (window (%layout-window state))
           (completion (loom::make-editor-completion
                        (window-buffer window) 20 0
                        (list (cons "one" "one")))))
      (expect (loom::%layout-completion-origin
               (editor-state-renderer state) window completion 6)
              :to-be nil)))
  (it
    "returns no origin when the completion anchor is above the window"
    (let* ((state (%fresh-layout-state :height 6 :renderer-height 6))
           (window (%layout-window state))
           (completion (loom::make-editor-completion
                        (window-buffer window) 0 0
                        (list (cons "one" "one")))))
      (setf (window-scroll-line window) 1)
      (expect (loom::%layout-completion-origin
               (editor-state-renderer state) window completion 6)
              :to-be nil)))
  (it
    "ignores completion items belonging to another buffer"
    (let* ((state (%fresh-layout-state))
           (window (%layout-window state))
           (completion (loom::make-editor-completion
                        (make-buffer) 0 0
                        (list (cons "one" "one")))))
      (let ((*editor-state* state))
        (setf (editor-state-completion state) completion)
        (expect (loom::%layout-active-completion window)
                :to-be nil))))
  (it
    "ignores completion objects with no candidates"
    (let* ((state (%fresh-layout-state))
           (window (%layout-window state))
           (completion (loom::make-editor-completion
                        (window-buffer window) 0 0 nil)))
      (let ((*editor-state* state))
        (setf (editor-state-completion state) completion)
        (expect (loom::%layout-active-completion window)
                :to-be nil))))
  (it
    "does not draw completion popups into a zero-width renderer"
    (let* ((state (%fresh-layout-state :width 0 :height 6
                                       :renderer-width 0 :renderer-height 6))
           (window (%layout-window state))
           (completion (loom::make-editor-completion
                        (window-buffer window) 0 0
                        (list (cons "one" "one")))))
      (setf (editor-state-completion state) completion)
      (let ((*editor-state* state))
        (loom::%layout-draw-completion
         (editor-state-renderer state) window 0))
      (expect (cl-tty-kit:screen-row-string (%layout-screen state) 0)
              :to-equal ""))))
