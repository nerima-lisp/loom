(in-package #:loom/test)

(defun %layout-install-diagnostics (state buffer diagnostics)
  (let ((session
          (make-lsp-session
           :transport (make-instance (quote %fake-lsp-transport))
           :root-path (loom/feature/lsp::%lsp-root-for-buffer buffer)
           :language-id
           (loom/feature/lsp::%lsp-language-id
            (loom/core/buffer:buffer-major-mode buffer)))))
    (setf (gethash (lsp-path-uri (buffer-path buffer))
                   (loom/feature/lsp::lsp-session-diagnostic-table session))
          diagnostics)
    (loom/feature/lsp::%lsp-register-session
     (editor-state-session state) session)
    (expect (loom/feature/lsp:lsp-session-for-buffer
             (editor-state-session state) buffer)
            :to-be session)
    session))

(describe
  "window buffer layout mode"
  (it
    "does not reserve a line-number gutter for the buffer menu"
    (let ((buffer (make-buffer :initial-content "buffer one")))
      (buffer-set-major-mode buffer :buffer-menu)
      (expect (loom::%layout-window-gutter-width buffer 80) :to-equal 0)))
  (it
    "draws both truncated and wrapped buffer views through the layout helper"
    (let ((truncated (%fresh-layout-state :content "abcdef" :width 3 :height 2))
          (wrapped (%fresh-layout-state :content "abcdef" :width 3 :height 2)))
      (let ((truncated-buffer (window-buffer (%layout-window truncated))))
        (buffer-set-truncate-lines truncated-buffer t)
        (loom::%layout-draw-window-buffer
         (editor-state-renderer truncated) (%layout-window truncated) 0))
      (let ((wrapped-buffer (window-buffer (%layout-window wrapped))))
        (buffer-set-truncate-lines wrapped-buffer nil)
        (loom::%layout-draw-window-buffer
         (editor-state-renderer wrapped) (%layout-window wrapped) 0))
      (expect (cl-tty-kit:screen-row-string (%layout-screen truncated) 0)
              :to-equal "abc")
      (expect (cl-tty-kit:screen-row-string (%layout-screen truncated) 1)
              :to-equal "   ")
      (expect (cl-tty-kit:screen-row-string (%layout-screen wrapped) 0)
              :to-equal "abc")
      (expect (cl-tty-kit:screen-row-string (%layout-screen wrapped) 1)
              :to-equal "def")))
  (it
    "renders Markdown display runs through the major-mode query"
    (let* ((state (%fresh-layout-state
                   :name "README.md"
                   :content "# Heading
<!-- comment -->
```text
code
```"
                   :height 7))
           (buffer (window-buffer (%layout-window state)))
           (screen (%layout-screen state)))
      (buffer-set-major-mode buffer :markdown)
      (loom::compose-frame state)
      (expect (cl-tty-kit:screen-row-string screen 0 :start 0 :end 9)
              :to-equal "# Heading")
      (expect (cl-tty-kit:screen-row-string screen 1 :start 0 :end 16)
              :to-equal "<!-- comment -->")
      (expect (cl-tty-kit:screen-row-string screen 3 :start 0 :end 4)
              :to-equal "code")
      (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 0 0))
              :to-equal (quote (:bold (:fg 117))))
      (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 0 1))
              :to-equal (quote ((:fg 61))))
      (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 0 3))
              :to-equal (quote ((:fg 84))))
      (progn (buffer-set-point buffer 2 0) (setf (loom/core/window-tree:window-scroll-line (%layout-window state)) 2))
      (loom::compose-frame state)
      (expect (cl-tty-kit:screen-row-string screen 0 :start 0 :end 7)
              :to-equal "```text")
      (expect (cl-tty-kit:screen-row-string screen 1 :start 0 :end 4)
              :to-equal "code")
      (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 1 0))
              :to-equal (quote ((:fg 84))))))
  (it
    "uses one visible buffer view for all reads in a rendered frame"
    (let* ((state (%fresh-layout-state
                   :name "README.md"
                   :content (format nil "# Heading~%text~%")
                   :height 5))
           (buffer (window-buffer (%layout-window state)))
           (screen (%layout-screen state))
           (builder-symbol
             (find-symbol "%BUILD-BUFFER-VISIBLE-VIEW" "LOOM/CORE/BUFFER"))
           (original-builder (symbol-function builder-symbol))
           (build-count 0))
      (buffer-set-major-mode buffer :markdown)
      (unwind-protect
           (progn
             (setf (symbol-function builder-symbol)
                   (lambda (target)
                     (incf build-count)
                     (funcall original-builder target)))
             (loom::compose-frame state)
             (expect build-count :to-equal 1)
             (expect (cl-tty-kit:screen-row-string screen 0 :start 0 :end 9)
                     :to-equal "# Heading")
             (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 0 0))
                     :to-equal (quote (:bold (:fg 117)))))
        (setf (symbol-function builder-symbol) original-builder)))))

(describe
  "syntax-highlighted layout drawing"
  (it
    "maps semantic tokens to styles while clipping at screen-cell boundaries"
    (let* ((renderer (make-loom-renderer 12 1))
           (line "(defun f あ)"))
      (loom/feature/syntax-highlighting:syntax-draw-highlighted-line
       renderer line 0 0 12)
      (let ((screen (cl-tty-kit:renderer-screen
                     (loom::%loom-renderer-cl-tty-renderer renderer))))
        (expect (cl-tty-kit:screen-row-string screen 0 :start 0 :end 12)
                :to-equal "(defun f あ )")
        (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 1 0))
                :to-equal '(:bold (:fg 212)))
        (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 0 0))
                :to-equal '((:fg 117)))))))

(describe
  "syntax-highlighted horizontal scrolling"
  (it-each
      (("あいうえお" 0 "あ い  ")
       ("あいうえお" 2 "い う  ")
       ("あいうえお" 3 " う え ")
       ("abc def" 0 "abc d")
       ("abc def" 2 "c def")
       ("abc def" 7 "     "))
      "draws ~S scrolled ~D cells right as ~S"
      (line start-column expected)
    (let ((renderer (make-loom-renderer 5 1)))
      (loom/feature/syntax-highlighting:syntax-draw-highlighted-line
       renderer line 0 0 5 :common-lisp start-column)
      (expect (cl-tty-kit:screen-row-string
               (cl-tty-kit:renderer-screen
                (loom::%loom-renderer-cl-tty-renderer renderer))
               0 :start 0 :end 5)
              :to-equal expected))))

(describe
  "zero-width and zero-height draw regions"
  (it
    "%layout-draw-file-tree does nothing for a zero-width sidebar"
    (with-layout-state (state)
      (let* ((screen (%layout-screen state))
             (before (cl-tty-kit:screen-row-string screen 0)))
        (loom::%layout-draw-file-tree screen (editor-state-file-tree state) 0 6)
        (expect (cl-tty-kit:screen-row-string screen 0) :to-equal before))))

  (it
    "%layout-draw-minibuffer does nothing for a zero-width terminal"
    (with-layout-state (state)
      (let* ((screen (%layout-screen state))
             (minibuffer (editor-state-minibuffer state))
             (before (cl-tty-kit:screen-row-string screen 0)))
        (minibuffer-message minibuffer "status")
        (loom::%layout-draw-minibuffer screen minibuffer 0 0)
        (expect (cl-tty-kit:screen-row-string screen 0) :to-equal before))))

  (it
    "leaves a point viewport unchanged when either dimension is empty"
    (dolist (dimensions '((:width 0 :height 0)))
      (with-layout-state (state :content "abcdef" :width (getf dimensions :width)
                                :height (getf dimensions :height))
        (let ((window (%layout-window state)))
          (setf (window-scroll-line window) 0
                (window-scroll-column window) 3)
          (loom::%layout-keep-point-visible
           (editor-state-renderer state) window)
          (expect (window-scroll-line window) :to-equal 0)
          (expect (window-scroll-column window) :to-equal 3))))))

(describe
  "minibuffer line selection"
  (it "shows an empty line for an inactive minibuffer"
    (expect (loom::%layout-minibuffer-line (make-minibuffer))
            :to-equal ""))
  (it "shows a transient message while inactive"
    (let ((minibuffer (make-minibuffer)))
      (minibuffer-message minibuffer "saved")
      (expect (loom::%layout-minibuffer-line minibuffer)
              :to-equal "saved")))
  (it "shows input without a prompt when active"
    (let ((minibuffer (make-minibuffer)))
      (minibuffer-activate minibuffer nil)
      (setf (loom/core/minibuffer::%minibuffer-input minibuffer) "query")
      (expect (loom::%layout-minibuffer-line minibuffer)
              :to-equal "query")))
  (it "concatenates the prompt and input when active"
    (let ((minibuffer (make-minibuffer)))
      (minibuffer-activate minibuffer "> ")
      (setf (loom/core/minibuffer::%minibuffer-input minibuffer) "query")
      (expect (loom::%layout-minibuffer-line minibuffer)
              :to-equal "> query"))))

(describe
  "minibuffer drawing"
  (it "truncates the minibuffer line to the drawing width"
    (let* ((state (%fresh-layout-state :width 8 :height 1))
           (renderer (editor-state-renderer state))
           (screen (%layout-screen state))
           (minibuffer (editor-state-minibuffer state)))
      (minibuffer-activate minibuffer "Prompt: ")
      (setf (loom/core/minibuffer::%minibuffer-input minibuffer) "query")
      (loom::%layout-draw-minibuffer renderer minibuffer 8 0)
      (expect (cl-tty-kit:screen-row-string screen 0)
              :to-equal "Prompt: ")))
  (it "draws a selected completion row at its popup origin"
    (let* ((state (%fresh-layout-state :width 12 :height 8))
           (window (%layout-window state))
           (completion (loom::make-editor-completion
                        (window-buffer window) 0 0
                        (list (cons "one" "one")
                              (cons "two" "two")))))
      (setf (loom::%editor-completion-index completion) 1
            (editor-state-completion state) completion)
      (let ((*editor-state* state))
        (loom::%layout-draw-completion
         (editor-state-renderer state) window 0))
      (let ((screen (%layout-screen state)))
        (expect (cl-tty-kit:screen-row-string screen 1 :start 0 :end 3)
                :to-equal "one")
        (expect (cl-tty-kit:screen-row-string screen 2 :start 0 :end 3)
                :to-equal "two")
        (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 0 2))
                :to-equal '(:bold (:fg 255) (:bg 239)))))))

(describe
  "mode line construction"
  (it
    "lists buffer state, name, major mode, and point"
    (let* ((renderer (make-loom-renderer 80 1))
           (buffer (make-buffer :name "notes.lisp" :initial-content "abc")))
      (buffer-set-major-mode buffer :common-lisp)
      (buffer-set-point buffer 0 1)
      (expect (loom::%layout-mode-line-text renderer buffer)
              :to-equal "-- notes.lisp   Common Lisp  Ln 1, Col 2")))

  (it "shows modified and read-only markers and only non-default wrapping"
    (let* ((renderer (make-loom-renderer 80 1))
           (buffer (make-buffer :name "README.md" :initial-content "text")))
      (buffer-set-major-mode buffer :markdown)
      (buffer-mark-modified buffer)
      (buffer-set-read-only buffer t)
      (expect (loom::%layout-mode-line-text renderer buffer)
              :to-equal "*% README.md   Markdown  Ln 1, Col 1")
      (loom/core/buffer:buffer-set-truncate-lines buffer t)
      (expect (loom::%layout-mode-line-text renderer buffer)
              :to-equal "*% README.md   Markdown  Ln 1, Col 1  Truncate")))

  (it
    "shows diagnostic counts by severity when the selected buffer has a session"
    (let* ((renderer (make-loom-renderer 80 1))
           (buffer (make-buffer :name "main.nix"
                                :path "/tmp/main.nix"
                                :initial-content "abc"))
           (state (make-editor-state
                   :session
                   (%make-test-editor-session
                    nil
                    :additional-slices (list :feature/lsp))))
           (session
             (%layout-install-diagnostics
              state buffer
              (list
               (make-lsp-diagnostic
                (make-lsp-range (make-lsp-position 0 0)
                                (make-lsp-position 0 1))
                "bad" :severity 1)
               (make-lsp-diagnostic
                (make-lsp-range (make-lsp-position 0 1)
                                (make-lsp-position 0 2))
                "warn" :severity 2)
               (make-lsp-diagnostic
                (make-lsp-range (make-lsp-position 0 2)
                                (make-lsp-position 0 3))
                "info" :severity 3)))))
      (unwind-protect
           (let ((*editor-state* state))
             (expect (loom::%layout-mode-line-text renderer buffer)
                     :to-equal
                     "-- main.nix   Fundamental  Diag: E1 W1 I1  Ln 1, Col 1"))
        (lsp-session-stop session))))

  (it
    "omits diagnostics when there is no session or no diagnostics"
    (let* ((renderer (make-loom-renderer 80 1))
           (buffer (make-buffer :name "main.nix" :path "/tmp/main.nix"))
           (state (make-editor-state
                   :session
                   (%make-test-editor-session
                    nil
                    :additional-slices (list :feature/lsp)))))
      (let ((*editor-state* state))
        (expect (loom::%layout-mode-line-text renderer buffer)
                :to-equal
                "-- main.nix   Fundamental  Ln 1, Col 1"))
      (let ((session (%layout-install-diagnostics state buffer nil)))
        (unwind-protect
             (let ((*editor-state* state))
               (expect (loom::%layout-mode-line-text renderer buffer)
                       :to-equal
                       "-- main.nix   Fundamental  Ln 1, Col 1"))
          (lsp-session-stop session)))))

  (it "keeps a shortened buffer name ahead of diagnostics at narrow widths"
    (let* ((renderer (make-loom-renderer 40 1))
           (buffer (make-buffer :name "これは診断件数確認用の非常に長い日本語バッファ名です.nix" :path "/tmp/main.nix"))
           (state (make-editor-state :session (%make-test-editor-session nil :additional-slices (list :feature/lsp))))
           (diagnostic (make-lsp-diagnostic (make-lsp-range (make-lsp-position 0 0) (make-lsp-position 0 1)) "bad" :severity 1))
           (session (%layout-install-diagnostics state buffer (list diagnostic))))
      (unwind-protect
           (let* ((*editor-state* state)
                  (text (loom::%layout-mode-line renderer buffer 40 "notes")))
             (expect (<= (loom-renderer-string-width renderer text) 40) :to-be-truthy)
             (expect (search "--" text) :to-equal 0)
             (expect (search "…" text) :to-be-truthy)
             (expect (search "Diag: E1" text) :to-be nil))
        (lsp-session-stop session))))

  (it
    "keeps full-width buffer names and point columns in screen cells"
    (let* ((renderer (make-loom-renderer 80 1))
           (buffer (make-buffer :name "日本語" :initial-content "あいう")))
      (buffer-set-point buffer 0 2)
      (expect (loom::%layout-mode-line-text renderer buffer)
              :to-equal "-- 日本語   Fundamental  Ln 1, Col 5")))

  (it
    "shortens the middle of a long buffer name at a cell boundary"
    (let* ((renderer (make-loom-renderer 14 1))
           (buffer (make-buffer :name "very-long-buffer-name")))
      (expect (loom::%layout-mode-line renderer buffer)
              :to-equal "-- very-…-name")
      (expect (loom-renderer-string-width
               renderer (loom::%layout-mode-line renderer buffer))
              :to-equal 14)))

  (it "drops the workspace when higher priority segments fill the width"
    (let* ((state (%fresh-layout-state :name "非常に長いバッファ名" :content "abc" :width 40))
           (*editor-state* state)
           (renderer (editor-state-renderer state))
           (buffer (window-buffer (%layout-window state)))
           (text (loom::%layout-mode-line renderer buffer 40 "main")))
      (expect (<= (loom-renderer-string-width renderer text) 40) :to-be-truthy)
      (expect (search "非常に長いバッファ名" text) :to-be-truthy)
      (expect (search "Workspace:" text) :to-be nil)))

  (it "includes the complete workspace name when the mode line has room"
    (let* ((state (%fresh-layout-state :name "notes.lisp" :content "abc" :width 100))
           (*editor-state* state)
           (renderer (editor-state-renderer state))
           (buffer (window-buffer (%layout-window state))))
      (expect (loom::%layout-mode-line renderer buffer 100 "main")
              :to-equal "-- notes.lisp   Fundamental  Ln 1, Col 1  Workspace: main")))

  (it
    "distinguishes selected and unselected leaf mode lines"
    (let* ((state (%fresh-layout-state :width 40 :height 6))
           (tree (editor-state-window-tree state))
           (left (window-tree-selected-window tree))
           (right (window-split tree left :vertical)))
      (window-set-buffer left (make-buffer :name "left"))
      (window-set-buffer right (make-buffer :name "right"))
      (loom::compose-frame state)
      (let ((screen (%layout-screen state)))
        (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 0 4))
                :to-equal '((:fg 61)))
        (expect (cl-tty-kit:cell-style (cl-tty-kit:screen-cell screen 20 4))
                :to-equal '(:reverse))))))

(describe
  "mode line frame height accounting"
  (it
    "leaves the only row for the minibuffer"
    (let* ((state (%fresh-layout-state :name "*scratch*" :content "body"
                                       :height 1))
           (minibuffer (editor-state-minibuffer state)))
      (minibuffer-message minibuffer "status")
      (loom::compose-frame state)
      (expect (search "*scratch*"
                      (cl-tty-kit:screen-row-string (%layout-screen state) 0))
              :to-be nil)
      (expect (cl-tty-kit:screen-row-string (%layout-screen state) 0)
              :to-equal (cl-tty-kit:pad-string "status" 40))))

  (it
    "uses the first row for a mode line at terminal height two"
    (let ((state (%fresh-layout-state :name "*scratch*" :content "body"
                                      :height 2)))
      (loom::compose-frame state)
      (expect (search "*scratch*"
                      (cl-tty-kit:screen-row-string (%layout-screen state) 0))
              :to-be-truthy)
      (expect (window-height (%layout-window state)) :to-equal 1)
      (expect (cl-tty-kit:screen-row-string (%layout-screen state) 1)
              :to-equal (cl-tty-kit:pad-string "" 40))))

  (it
    "keeps buffer content, mode line, and minibuffer rows separate"
    (let* ((state (%fresh-layout-state :name "*scratch*" :content "body"
                                       :height 6))
           (minibuffer (editor-state-minibuffer state)))
      (minibuffer-message minibuffer "status")
      (loom::compose-frame state)
      (expect (cl-tty-kit:screen-row-string (%layout-screen state) 0
                                             :start 0 :end 4)
              :to-equal "body")
      (expect (search "*scratch*"
                      (cl-tty-kit:screen-row-string (%layout-screen state) 4))
              :to-be-truthy)
      (expect (cl-tty-kit:screen-row-string (%layout-screen state) 5
                                             :start 0 :end 6)
              :to-equal "status"))))

(describe "priority mode line"
  (it "does not start a Git process while drawing"
    (let* ((renderer (make-loom-renderer 80 1))
           (buffer (make-buffer :name "source.lisp" :path "/tmp/source.lisp")))
      (setf (gethash buffer loom/feature/git::*mode-line-branches*) "cached-branch")
      (with-replaced-function
          (process-kit:run-command (lambda (&rest arguments)
                             (declare (ignore arguments))
                             (error "Git was called during mode line drawing")))
        (expect (search "cached-branch" (loom::%layout-mode-line renderer buffer 80))
                :to-be-truthy))))
  (cl-weave:it-property "keeps status and a buffer name at usable widths"
      ((width (cl-weave:gen-integer :min 3 :max 160)))
    (let* ((renderer (make-loom-renderer 160 1))
           (buffer (make-buffer :name "a-very-long-buffer-name.lisp"))
           (text (loom::%layout-mode-line renderer buffer width)))
      (expect (<= (loom-renderer-string-width renderer text) width) :to-be t)
      (expect (search "--" text) :to-equal 0)
      (expect (or (search "…" text) (search "a-very-long-buffer-name.lisp" text))
              :to-be-truthy))))

(describe "mode line priority boundaries"
  (it "drops lower priority segments across width boundaries"
    (let* ((renderer (make-loom-renderer 80 1))
           (buffer (make-buffer :name "a.lisp" :path "/tmp/a.lisp")))
      (buffer-set-major-mode buffer :common-lisp)
      (loom/core/buffer:buffer-set-truncate-lines buffer nil)
      (setf (gethash buffer loom/feature/git::*mode-line-branches*) "br"
            (gethash buffer loom/feature/files::*file-buffer-snapshots*)
            (loom/feature/files::%make-file-snapshot
             :text "" :format (loom/feature/files::%make-file-format
                               :encoding :utf-8 :newline :crlf)))
      (loop for width from 30 to 60
            for expected = (cond
                             ((< width 37) "-- a.lisp   Common Lisp")
                             ((< width 45) "-- a.lisp   Common Lisp  Ln 1, Col 1")
                             ((< width 51) "-- a.lisp   Common Lisp  Ln 1, Col 1  Git:br")
                             ((< width 57) "-- a.lisp   Common Lisp  Ln 1, Col 1  Git:br  CRLF")
                             (t "-- a.lisp   Common Lisp  Ln 1, Col 1  Git:br  CRLF  Wrap"))
            do (expect (loom::%layout-mode-line renderer buffer width)
                       :to-equal expected)))))
