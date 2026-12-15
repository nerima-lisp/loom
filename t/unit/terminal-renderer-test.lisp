(in-package #:loom/test)

(describe
  "wide-character ANSI output"
  (it-each
      (("あX" "あX   ")
       ("😀X" "😀X   ")
       ("あ X" "あ X  ")
       ("😀 X" "😀 X  ")
       ("A X" "A X   "))
      "renders ~S without emitting a wide-character spacer"
      (text expected)
    (let ((screen (cl-tty-kit:make-screen 6 1)))
      (cl-tty-kit:screen-write-string screen 0 0 text)
      (let* ((cells (cl-tty-kit::screen-cells screen))
             (output (with-output-to-string (stream)
                       (cl-tty-kit::%write-cell-range cells 0 6 stream))))
        (expect output :to-equal expected)
        (expect (cl-tty-kit::%cell-range-rendered-length cells 0 6)
                :to-equal (length output)))))

  (it
    "preserves style transitions after a wide character"
    (let ((screen (cl-tty-kit:make-screen 6 1)))
      (cl-tty-kit:screen-write-string screen 0 0 "あ" :style '(:bold))
      (cl-tty-kit:screen-write-string screen 2 0 "X")
      (let* ((cells (cl-tty-kit::screen-cells screen))
             (output (with-output-to-string (stream)
                       (cl-tty-kit::%write-cell-range cells 0 6 stream))))
        (expect output :to-contain (format nil "あ~C[0mX" #\Escape))
        (expect (cl-tty-kit::%cell-range-rendered-length cells 0 6)
                :to-equal (length output)))))

  (it
    "does not consume the first cell of the next row"
    (let ((renderer (cl-tty-kit:make-renderer 4 2)))
      (cl-tty-kit:screen-write-string (cl-tty-kit:renderer-screen renderer)
                                     2 0 "あ")
      (cl-tty-kit:screen-write-string (cl-tty-kit:renderer-screen renderer)
                                     0 1 "X")
      (expect (cl-tty-kit:renderer-render renderer)
              :to-contain (format nil "  あ~C~%X   " #\Return))))

  (it-each
      ((2 "あ") (-1 "あ  "))
      "repaints the wide lead when a planned update starts in its spacer (end ~S)"
      (end expected)
    (let* ((screen (cl-tty-kit:make-screen 4 1))
           (plan (cl-tty-kit::%make-screen-diff-plan screen)))
      (cl-tty-kit:screen-write-string screen 0 0 "あ")
      (cl-tty-kit::%record-diff-operation plan 1 end)
      (let ((output (with-output-to-string (stream)
                      (cl-tty-kit::%write-diff-plan screen plan stream))))
        (expect output :to-equal (format nil "~C[1;1H~A" #\Escape expected))
        (expect (cl-tty-kit::%diff-plan-rendered-length screen plan)
                :to-equal (length output)))))

  (it
    "repaints the wide lead for an unplanned spacer update"
    (let ((screen (cl-tty-kit:make-screen 12 2))
          (previous (cl-tty-kit:make-screen 12 2)))
      (cl-tty-kit:screen-write-string screen 0 0 "あX")
      (cl-tty-kit:screen-write-string previous 0 0 "あX")
      (cl-tty-kit:screen-write-string previous 1 0 "A")
      (let ((repaint nil)
            (output nil))
        (setf output
              (with-output-to-string (stream)
                (setf repaint
                      (nth-value 2
                        (cl-tty-kit::%write-preferred-diff screen previous stream)))))
        (expect repaint :to-be-falsy)
        (expect output :to-equal (format nil "~C[1;1Hあ" #\Escape)))))

  (it
    "counts unplanned wide-only updates exactly and prefers the shorter diff"
    (let ((screen (cl-tty-kit:make-screen 12 1))
          (previous (cl-tty-kit:make-screen 12 1)))
      (cl-tty-kit:screen-write-string screen 0 0 "ああああああ")
      (cl-tty-kit:screen-write-string previous 0 0 "AAAAAAAAAAAA")
      (let ((output (with-output-to-string (stream)
                      (cl-tty-kit::%write-diff screen previous stream))))
        (expect (cl-tty-kit::%diff-render-length
                 screen previous most-positive-fixnum)
                :to-equal (length output))
        (let ((stream (make-string-output-stream)))
          (expect (nth-value 2
                    (cl-tty-kit::%write-preferred-diff screen previous stream))
                  :to-be-falsy)
          (expect (get-output-stream-string stream) :to-equal output)))))

  (it-each
      ((6 "あ") (-1 "あ  "))
      "normalizes a planned spacer update on the second row (end ~S)"
      (end expected)
    (let* ((screen (cl-tty-kit:make-screen 4 2))
           (plan (cl-tty-kit::%make-screen-diff-plan screen)))
      (cl-tty-kit:screen-write-string screen 0 1 "あ")
      (cl-tty-kit::%record-diff-operation plan 5 end)
      (let ((output (with-output-to-string (stream)
                      (cl-tty-kit::%write-diff-plan screen plan stream))))
        (expect output :to-equal (format nil "~C[2;1H~A" #\Escape expected))
        (expect (cl-tty-kit::%diff-plan-rendered-length screen plan)
                :to-equal (length output)))))

  (it-each
      ((0 0 "あ") (3 1 "😀") (10 1 "あ"))
      "clears a replaced wide spacer in an unplanned diff at ~S, ~S"
      (column row glyph)
    (let ((previous (cl-tty-kit:make-screen 12 2)))
      (cl-tty-kit:screen-write-string previous column row glyph)
      (let ((screen (cl-tty-kit:screen-copy previous)))
        (cl-tty-kit:screen-write-string screen column row "X")
        (let ((output (with-output-to-string (stream)
                        (cl-tty-kit::%write-diff screen previous stream))))
          (expect output :to-equal
                  (format nil "~C[~D;~DHX " #\Escape (1+ row) (1+ column)))
          (expect (cl-tty-kit::%diff-render-length
                   screen previous most-positive-fixnum)
                  :to-equal (length output))))))

  (it-each
      ((0 0 "あ") (3 1 "😀") (10 1 "あ"))
      "clears a replaced wide spacer beyond the dirty end at ~S, ~S"
      (column row glyph)
    (let* ((renderer (cl-tty-kit:make-renderer 12 2))
           (screen (cl-tty-kit:renderer-screen renderer)))
      (cl-tty-kit:screen-write-string screen column row glyph)
      (cl-tty-kit:renderer-render renderer)
      (cl-tty-kit:screen-write-string screen column row "X")
      (let ((output (cl-tty-kit:renderer-render renderer)))
        (expect output :to-equal
                (format nil "~C[~D;~DHX " #\Escape (1+ row) (1+ column)))
        (expect (cl-tty-kit:renderer-render renderer) :to-equal ""))))

  (it
    "keeps the repaint lower bound valid for wide-only rows"
    (let ((screen (cl-tty-kit:make-screen 6 2)))
      (dotimes (row 2)
        (cl-tty-kit:screen-write-string screen 0 row "あ😀あ"))
      (expect (cl-tty-kit::%minimum-screen-render-length screen)
              :to-be-less-than-or-equal (cl-tty-kit::%screen-render-length screen)))))

(defun %lines-buffer (&rest lines)
  "Return a fresh buffer whose content is LINES joined by newlines, for
LOOM-RENDERER-DRAW-BUFFER tests that only care about BUFFER-LINE-COUNT and
BUFFER-LINE, not point/mark/undo state."
  (make-buffer :initial-content (format nil "~{~A~^~%~}" lines)))

(describe
  "make-loom-renderer / private CL-TTY-KIT renderer"
  (it
    "wraps a real cl-tty-kit renderer of the requested size"
    (let* ((renderer (make-loom-renderer 10 4))
           (cl-tty-renderer (loom::%loom-renderer-cl-tty-renderer renderer)))
      (expect (typep cl-tty-renderer 'cl-tty-kit:renderer) :to-be-truthy)
      (expect (cl-tty-kit:renderer-width cl-tty-renderer) :to-equal 10)
      (expect (cl-tty-kit:renderer-height cl-tty-renderer) :to-equal 4))))

(describe
  "loom-renderer-draw-buffer"
  (it
    "writes buffer lines into the renderer's screen at the given rect"
    (let* ((buffer (%lines-buffer "hello world" "second line, too long"))
           (renderer (make-loom-renderer 10 3)))
      (loom-renderer-draw-buffer renderer buffer 0 0 5 2)
      (let ((screen (cl-tty-kit:renderer-screen
                     (loom::%loom-renderer-cl-tty-renderer renderer))))
        (expect (cl-tty-kit:screen-to-string screen)
                :to-equal
                (format nil "hello     ~%secon     ~%          ")))))

  (it
    "leaves rows past the buffer's line count untouched"
    (let* ((buffer (%lines-buffer "only line"))
           (renderer (make-loom-renderer 6 3)))
      (loom-renderer-draw-buffer renderer buffer 0 0 6 3)
      (let ((screen (cl-tty-kit:renderer-screen
                     (loom::%loom-renderer-cl-tty-renderer renderer))))
        (expect (cl-tty-kit:screen-to-string screen)
                :to-equal
                (format nil "only l~%      ~%      ")))))

  (it
    "draws a viewport beginning at the requested line"
    (let* ((buffer (%lines-buffer "zero" "one" "two"))
           (renderer (make-loom-renderer 4 2)))
      (loom-renderer-draw-buffer renderer buffer 0 0 4 2 :start-line 1)
      (let ((screen (cl-tty-kit:renderer-screen
                     (loom::%loom-renderer-cl-tty-renderer renderer))))
        (expect (cl-tty-kit:screen-to-string screen)
                :to-equal (format nil "one ~%two "))))))

(describe
  "loom-renderer-string-width / loom-renderer-truncate-string"
  (it
    "measures and clips text in terminal cells"
    (let ((renderer (make-loom-renderer 8 1)))
      (expect (loom-renderer-string-width renderer "aあb") :to-equal 4)
      (expect (loom-renderer-truncate-string renderer "aあb" 3)
              :to-equal "aあ")
      (expect (loom-renderer-truncate-string renderer "aあb" 2)
              :to-equal "a")
      (expect (loom-renderer-truncate-string renderer "aあb" 0)
              :to-equal "")))
  (it "counts private-use icons and Powerline ends as one cell" (let ((renderer (make-loom-renderer 8 1))) (dolist (code (quote (#xE5FF #xE6B0 #xF313 #xE73E #xE633 #xF15B #xE0B6 #xE0B4))) (let ((glyph (string (code-char code)))) (expect (loom-renderer-string-width renderer glyph) :to-equal 1) (expect (loom-renderer-truncate-string renderer (concatenate (quote string) glyph "x") 1) :to-equal glyph))))))

(describe
  "loom-renderer-wrap-segments"
  (it-each
      (("" 5 ((0 . 0)))
       ("abc" 5 ((0 . 3)))
       ("abcde" 5 ((0 . 5)))
       ("abcdef" 5 ((0 . 5) (5 . 6)))
       ("abcdefghijk" 5 ((0 . 5) (5 . 10) (10 . 11)))
       ("あいうえお" 5 ((0 . 2) (2 . 4) (4 . 5)))
       ("あいうえお" 4 ((0 . 2) (2 . 4) (4 . 5)))
       ("aあb" 3 ((0 . 2) (2 . 3)))
       ("あ" 1 ((0 . 1)))
       ("abc" 0 ((0 . 3))))
      "wraps ~S at width ~D into ~S"
      (text width expected)
    (expect (loom-renderer-wrap-segments (make-loom-renderer 8 1) text width)
            :to-equal expected)))

(describe
  "loom-renderer-segment-cells / loom-renderer-segment-column"
  (it
    "carries a goal column across rows in cells, clamped to the shorter row"
    (let ((renderer (make-loom-renderer 8 1)))
      (expect (loom-renderer-segment-cells renderer "あいうえお" '(2 . 4) 3)
              :to-equal 2)
      (expect (loom-renderer-segment-column renderer "あいうえお" '(2 . 4) 2)
              :to-equal 3)
      (expect (loom-renderer-segment-column renderer "あいうえお" '(4 . 5) 4)
              :to-equal 5)
      (expect (loom-renderer-segment-column renderer "あいうえお" '(0 . 2) 3)
              :to-equal 1))))

(describe
  "loom-renderer-clip-index"
  (it-each
      (("aあb" 0 0 0)
       ("aあb" 1 1 0)
       ("aあb" 2 2 1)
       ("aあb" 3 2 0)
       ("aあb" 4 3 0)
       ("aあb" 9 3 0)
       ("abc" 2 2 0)
       ("" 0 0 0)
       ("" 3 0 0))
      "clips ~S at column ~D to character ~D after ~D blank cells"
      (text start-column expected-index expected-blank)
    (let ((renderer (make-loom-renderer 8 1)))
      (multiple-value-bind (index blank)
          (loom-renderer-clip-index renderer text start-column)
        (expect index :to-equal expected-index)
        (expect blank :to-equal expected-blank)))))

(describe
  "loom-renderer-present"
  (it
    "flushes to the given stream and returns the renderer"
    (let* ((buffer (%lines-buffer "hi"))
           (renderer (make-loom-renderer 4 1)))
      (loom-renderer-draw-buffer renderer buffer 0 0 4 1)
      (let ((output (make-string-output-stream)))
        (expect (loom-renderer-present renderer :stream output) :to-be renderer)
        (expect (> (length (get-output-stream-string output)) 0) :to-be-truthy)))))

(describe
  "loom-renderer drawing primitives"
  (it
    "writes, draws, clears, and presents a cursor"
    (let ((renderer (make-loom-renderer 6 3)))
      (expect (loom-renderer-width renderer) :to-equal 6)
      (expect (loom-renderer-height renderer) :to-equal 3)
      (expect (loom-renderer-write-string renderer 0 0 "x") :to-be renderer)
      (expect (loom-renderer-draw-horizontal-line renderer 1 1 3)
              :to-be renderer)
      (expect (loom-renderer-draw-vertical-line renderer 4 0 3)
              :to-be renderer)
      (expect (cl-tty-kit:screen-to-string
               (cl-tty-kit:renderer-screen
                (loom::%loom-renderer-cl-tty-renderer renderer)))
              :to-contain "x")
      (expect (loom-renderer-clear renderer) :to-be renderer)
      (expect (cl-tty-kit:screen-to-string
               (cl-tty-kit:renderer-screen
                (loom::%loom-renderer-cl-tty-renderer renderer)))
              :to-equal (format nil "      ~%      ~%      "))
      (let ((output (make-string-output-stream)))
        (expect
         (loom-renderer-present
          renderer
          :stream output
          :cursor (cl-tty-kit:make-cursor
                                             :x 2
                                             :y 1
                                             :visible nil))
         :to-be renderer)
        (expect (> (length (get-output-stream-string output)) 0)
                :to-be-truthy)))))

(defun %present-output (renderer &rest options)
  (let ((output (make-string-output-stream)))
    (apply #'loom-renderer-present renderer :stream output options)
    (get-output-stream-string output)))

(describe
  "loom-renderer-present synchronized output"
  (it
    "encloses a frame that writes in DEC 2026 and leaves an idle frame silent"
    (let ((renderer (make-loom-renderer 4 1))
          (begin (cl-tty-kit:ansi-begin-synchronized-update))
          (end (cl-tty-kit:ansi-end-synchronized-update)))
      (loom-renderer-write-string renderer 0 0 "hi")
      (let ((frame (%present-output renderer :synchronized t)))
        (expect (search begin frame) :to-equal 0)
        (expect (search end frame :from-end t)
                :to-equal (- (length frame) (length end))))
      (expect (%present-output renderer :synchronized t) :to-equal "")))
  (it
    "writes no DEC 2026 sequence unless asked"
    (let ((renderer (make-loom-renderer 4 1)))
      (loom-renderer-write-string renderer 0 0 "hi")
      (expect (search "?2026" (%present-output renderer)) :to-be-falsy))))

(describe
  "loom-renderer hyperlinks"
  (it
    "percent-encodes a path and names no host"
    (expect (loom-renderer-file-uri "/a b/é.txt")
            :to-equal "file:///a%20b/%C3%A9.txt"))
  (it
    "rewrites linked cells inside OSC 8 without changing them, once per change"
    (let* ((renderer (make-loom-renderer 8 1))
           (escape (string (code-char 27)))
           (opening (format nil "~A]8;;file:///x~A\\" escape escape))
           (closing (format nil "~A]8;;~A\\" escape escape)))
      (loom-renderer-write-string renderer 0 0 "abcdef")
      (loom-renderer-add-link renderer 1 0 3 "file:///x")
      (let* ((frame (%present-output renderer))
             (start (search opening frame))
             (stop (search closing frame)))
        (expect start :to-be-truthy)
        (expect (remove-if (lambda (character) (char= character (code-char 27)))
                           (subseq frame (+ start (length opening)) stop))
                :to-contain "bcd"))
      (loom-renderer-clear-links renderer)
      (loom-renderer-add-link renderer 1 0 3 "file:///x")
      (expect (%present-output renderer) :to-equal "")
      (loom-renderer-clear-links renderer)
      (expect (search "]8;" (%present-output renderer)) :to-be-falsy))))

(describe
  "loom-renderer hyperlinks over wide characters"
  (it-each
      ((("あXY") 0 4 "あXY")
       (("XあY") 1 3 "あY")
       (("😀XY") 0 4 "😀XY"))
      "rewrites ~S without a spacer after the wide character"
      (text start width expected)
    (let* ((renderer (make-loom-renderer 8 1))
           (escape (string (code-char 27)))
           (opening (format nil "~A]8;;file:///x~A\\" escape escape))
           (closing (format nil "~A]8;;~A\\" escape escape)))
      (loom-renderer-write-string renderer 0 0 (first text))
      (loom-renderer-add-link renderer start 0 width "file:///x")
      (let* ((frame (%present-output renderer))
             (from (+ (search opening frame) (length opening)))
             (inside (subseq frame from (search closing frame :start2 from))))
        (expect (remove-if (lambda (character) (char= character (code-char 27)))
                           inside)
                :to-contain expected)
        (expect (search (format nil "~A ~A" (subseq expected 0 1)
                                (subseq expected 1 2))
                        inside)
                :to-be-falsy)))))

(describe
  "loom-renderer hyperlinks under overdrawn cells"
  (it "links a region whose cells still show the recorded text"
    (let ((renderer (make-loom-renderer 8 1)))
      (loom-renderer-write-string renderer 0 0 "abcd")
      (loom-renderer-add-link renderer 0 0 4 "file:///x" "abcd")
      (expect (search "]8;;file:///x" (%present-output renderer)) :to-be-truthy)))
  (it "drops a link whose cells another drawing replaced"
    (let ((renderer (make-loom-renderer 8 1)))
      (loom-renderer-write-string renderer 0 0 "ab+-")
      (loom-renderer-add-link renderer 0 0 4 "file:///x" "abcd")
      (expect (search "]8;" (%present-output renderer)) :to-be-falsy))))
