(in-package #:loom)

(defstruct (%loom-renderer-glyph
              (:constructor %make-loom-renderer-glyph (x y text width style))
              (:copier nil))
    (x 0 :type fixnum :read-only t)
    (y 0 :type fixnum :read-only t)
    (text "" :type string :read-only t)
    (width 1 :type fixnum :read-only t)
    (style "" :type string :read-only t))

  (defstruct (loom-renderer
              (:conc-name %loom-renderer-)
              (:constructor %make-loom-renderer (cl-tty-renderer))
              (:copier nil))
    "A loom renderer backed by a single CL-TTY-KIT renderer object."
    cl-tty-renderer
    (glyphs (make-hash-table :test #'eql) :type hash-table)
    (presented-glyphs (make-hash-table :test #'eql) :type hash-table)
    (links nil :type list)
    (presented-links nil :type list)
    (images nil :type list)
    (presented-images nil)
    (kitty-emitted-p nil)
    (blank-cell nil))

  (defstruct (%loom-renderer-image
              (:constructor %make-loom-renderer-image
                  (x y columns rows protocol sequence))
              (:copier nil))
    (x 0 :type fixnum :read-only t)
    (y 0 :type fixnum :read-only t)
    (columns 1 :type fixnum :read-only t)
    (rows 1 :type fixnum :read-only t)
    (protocol :kitty :type symbol :read-only t)
    (sequence "" :type string :read-only t))

  (defstruct (%loom-renderer-link
              (:constructor %make-loom-renderer-link (x y width uri text))
              (:copier nil))
    (x 0 :type fixnum :read-only t)
    (y 0 :type fixnum :read-only t)
    (width 1 :type fixnum :read-only t)
    (uri "" :type string :read-only t)
    (text nil :type (or null string) :read-only t))

  (defun %loom-renderer-glyph-key (renderer x y)
    (+ x (* y (cl-tty-kit:renderer-width
               (%loom-renderer-cl-tty-renderer renderer)))))

  (defun %loom-renderer-clear-glyphs-in-region (renderer x y width height)
    (when (and (plusp width) (plusp height))
      (let ((glyphs (%loom-renderer-glyphs renderer))
            (right (+ x width))
            (bottom (+ y height)))
        (maphash
         (lambda (key glyph)
           (when (and (<= y (%loom-renderer-glyph-y glyph))
                      (< (%loom-renderer-glyph-y glyph) bottom)
                      (< (%loom-renderer-glyph-x glyph) right)
                      (< x (+ (%loom-renderer-glyph-x glyph)
                              (%loom-renderer-glyph-width glyph))))
             (remhash key glyphs)))
         glyphs)))
    renderer)

  (defun %loom-renderer-style-sequence (style)
    (apply #'cl-tty-kit:style-ansi
           (cl-tty-kit:cell-style (cl-tty-kit:make-cell :style style))))

  (defun %loom-renderer-screen-compatible-prefix (text available-cells tab-width)
    (loop with source-index = 0
          with screen-column = 0
          for grapheme in (cl-tty-kit:string-graphemes text)
          for advance =
            (max 1 (%loom-renderer-grapheme-advance
                    grapheme screen-column tab-width))
          do (when (> (+ screen-column advance) available-cells)
               (return (subseq text 0 source-index)))
             (incf source-index (length grapheme))
             (incf screen-column advance)
          finally (return text)))

  (defun %loom-renderer-screen-text-and-glyphs (text x y tab-width style-sequence)
    (let ((cell-column 0)
          (glyphs nil))
      (values
       (with-output-to-string (output)
         (dolist (grapheme (cl-tty-kit:string-graphemes text))
           (let* ((advance
                    (max 1 (%loom-renderer-grapheme-advance
                            grapheme cell-column tab-width)))
                  (grapheme-width (length grapheme)))
             (if (> grapheme-width 1)
                 (progn
                   (write-string
                    (make-string advance :initial-element #\Space)
                    output)
                   (push (%make-loom-renderer-glyph
                          (+ x cell-column) y grapheme advance style-sequence)
                         glyphs))
                 (write-string grapheme output))
             (incf cell-column advance))))
       (nreverse glyphs)
       cell-column)))

  (defun loom-renderer-write-string (renderer x y string &key style (tab-width 8))
    "Write STRING at (X, Y), expanding tabs and clipping to screen-safe graphemes.
Returns RENDERER."
    (let* ((style (if (and (consp style) (eq (first style) :face))
                      (loom/feature/face:%face-style (second style))
                      style))
           (expanded
             (if (find #\Tab string)
                 (nth-value 0
                            (%loom-renderer-expand-tabs
                             string :tab-width tab-width :start-column x))
                 string))
           (screen-width (loom-renderer-width renderer))
           (visible
             (if (and (integerp x) (<= 0 x screen-width))
                 (%loom-renderer-screen-compatible-prefix
                  expanded (- screen-width x) tab-width)
                 expanded))
           (style-sequence (%loom-renderer-style-sequence style)))
      (multiple-value-bind (screen-text glyphs cell-width)
          (%loom-renderer-screen-text-and-glyphs
           visible x y tab-width style-sequence)
        (cl-tty-kit:screen-write-string
         (cl-tty-kit:renderer-screen (%loom-renderer-cl-tty-renderer renderer))
         x y screen-text :style style)
        (%loom-renderer-clear-glyphs-in-region renderer x y cell-width 1)
        (dolist (glyph glyphs)
          (setf (gethash (%loom-renderer-glyph-key
                          renderer
                          (%loom-renderer-glyph-x glyph)
                          (%loom-renderer-glyph-y glyph))
                         (%loom-renderer-glyphs renderer))
                glyph)))
      renderer))

(defun make-loom-renderer (width height)
  "Create and return a new loom renderer backed by a CL-TTY-KIT screen and
double-buffered diff renderer (as if by CL-TTY-KIT:MAKE-SCREEN and
CL-TTY-KIT:MAKE-RENDERER) of the given WIDTH and HEIGHT, in terminal columns
and rows respectively."
  (%make-loom-renderer (cl-tty-kit:make-renderer width height)))

(defun loom-renderer-width (renderer)
  "Return RENDERER's width in terminal columns."
  (cl-tty-kit:renderer-width (%loom-renderer-cl-tty-renderer renderer)))

(defun loom-renderer-height (renderer)
  "Return RENDERER's height in terminal rows."
  (cl-tty-kit:renderer-height (%loom-renderer-cl-tty-renderer renderer)))



(defun loom-renderer-draw-horizontal-line (renderer x y length)
  "Draw a horizontal line of LENGTH cells at (X, Y) on RENDERER's screen.
Returns RENDERER."
  (cl-tty-kit:screen-draw-horizontal-line
   (cl-tty-kit:renderer-screen (%loom-renderer-cl-tty-renderer renderer))
   x y length)
  (%loom-renderer-clear-glyphs-in-region renderer x y length 1)
  renderer)

(defun loom-renderer-draw-vertical-line (renderer x y length)
  "Draw a vertical line of LENGTH cells at (X, Y) on RENDERER's screen.
Returns RENDERER."
  (cl-tty-kit:screen-draw-vertical-line
   (cl-tty-kit:renderer-screen (%loom-renderer-cl-tty-renderer renderer))
   x y length)
  (%loom-renderer-clear-glyphs-in-region renderer x y 1 length)
  renderer)

(defun loom-renderer-clear (renderer)
  "Clear RENDERER's screen. Returns RENDERER."
  (let ((screen (cl-tty-kit:renderer-screen (%loom-renderer-cl-tty-renderer renderer))))
    (cl-tty-kit:screen-clear screen)
    (setf (%loom-renderer-blank-cell renderer) (cl-tty-kit:screen-cell screen 0 0)))
  (clrhash (%loom-renderer-glyphs renderer))
  renderer)

(defun %loom-renderer-draw-buffer-row (renderer buffer x y width line-number line-count)
  (when (< line-number line-count)
    (let* ((mode (buffer-major-mode buffer))
           (tab-width
             (max 1 (loom/feature/mode:major-mode-tab-width mode)))
           (text (nth-value 0
                            (%loom-renderer-expand-tabs
                             (buffer-visible-line buffer line-number)
                             :tab-width tab-width)))
           (visible (loom-renderer-truncate-string renderer text width)))
      (loom-renderer-write-string renderer x y visible)))
  renderer)

(defun loom-renderer-draw-buffer (renderer buffer x y width height &key (start-line 0))
  "Draw BUFFER's currently visible region into RENDERER's screen, occupying
the rectangle whose top-left corner is (X, Y) and which is WIDTH columns by
HEIGHT rows, all in screen-cell coordinates. Does not itself flush anything
to a terminal -- see LOOM-RENDERER-PRESENT. Returns RENDERER."
  (let ((line-count (buffer-visible-line-count buffer)))
    (dotimes (row height)
      (%loom-renderer-draw-buffer-row renderer buffer x (+ y row) width
                                      (+ start-line row) line-count))
    renderer))

(defun %loom-renderer-glyph-same-p (left right)
    (and left right
         (= (%loom-renderer-glyph-x left) (%loom-renderer-glyph-x right))
         (= (%loom-renderer-glyph-y left) (%loom-renderer-glyph-y right))
         (= (%loom-renderer-glyph-width left) (%loom-renderer-glyph-width right))
         (string= (%loom-renderer-glyph-text left)
                  (%loom-renderer-glyph-text right))
         (string= (%loom-renderer-glyph-style left)
                  (%loom-renderer-glyph-style right))))

  (defun %loom-renderer-clear-presented-glyphs (renderer stream)
    (let ((presented (%loom-renderer-presented-glyphs renderer))
          (current (%loom-renderer-glyphs renderer))
          (screen
            (cl-tty-kit:renderer-screen (%loom-renderer-cl-tty-renderer renderer)))
          (stale nil))
      (maphash
       (lambda (key glyph)
         (unless (%loom-renderer-glyph-same-p glyph (gethash key current))
           (push (cons key glyph) stale)))
       presented)
      (when stale
        (write-string (cl-tty-kit:ansi-save-cursor) stream)
        (dolist (entry (sort stale #'< :key #'car))
          (let ((glyph (cdr entry)))
            (write-string
             (cl-tty-kit:ansi-move-cursor
              (1+ (%loom-renderer-glyph-y glyph))
              (1+ (%loom-renderer-glyph-x glyph)))
             stream)
            (loop for column from (%loom-renderer-glyph-x glyph)
                  below (+ (%loom-renderer-glyph-x glyph)
                           (%loom-renderer-glyph-width glyph))
                  for cell = (cl-tty-kit:screen-cell
                              screen column (%loom-renderer-glyph-y glyph))
                  for style-sequence =
                    (apply #'cl-tty-kit:style-ansi
                           (cl-tty-kit:cell-style cell))
                  do (write-string style-sequence stream)
                     (write-char #\Space stream)
                     (unless (zerop (length style-sequence))
                       (write-string (cl-tty-kit:ansi-reset-style) stream))))
        (write-string (cl-tty-kit:ansi-reset-style) stream)
        (write-string (cl-tty-kit:ansi-restore-cursor) stream))))) (defun %loom-renderer-overlay-glyphs (renderer stream)
    (let ((glyphs (%loom-renderer-glyphs renderer))
          (entries nil))
      (maphash (lambda (key glyph)
                 (push (cons key glyph) entries))
               glyphs)
      (when entries
        (write-string (cl-tty-kit:ansi-save-cursor) stream)
        (dolist (entry (sort entries #'< :key #'car))
          (let ((glyph (cdr entry)))
            (write-string
             (cl-tty-kit:ansi-move-cursor
              (1+ (%loom-renderer-glyph-y glyph))
              (1+ (%loom-renderer-glyph-x glyph)))
             stream)
            (write-string (%loom-renderer-glyph-style glyph) stream)
            (write-string (%loom-renderer-glyph-text glyph) stream)
            (write-string (cl-tty-kit:ansi-reset-style) stream)))
        (write-string (cl-tty-kit:ansi-restore-cursor) stream)))) (defun %loom-renderer-snapshot-glyphs (renderer)
    (let ((presented (%loom-renderer-presented-glyphs renderer)))
      (clrhash presented)
      (maphash (lambda (key glyph)
                 (setf (gethash key presented) glyph))
               (%loom-renderer-glyphs renderer)))
    renderer) (defun loom-renderer-present (renderer &key stream cursor synchronized)
    "Flush RENDERER's pending screen diff to STREAM and position the terminal
cursor at CURSOR when supplied. When SYNCHRONIZED is true, a frame that writes
anything is enclosed in DEC private mode 2026 begin and end sequences; a frame
with no change writes nothing. Returns RENDERER."
    (let ((visible-images (%loom-renderer-visible-images renderer)))
    (when (%loom-renderer-sixel-stale-p renderer visible-images)
      (cl-tty-kit:renderer-invalidate (%loom-renderer-cl-tty-renderer renderer)))
    (let* ((output-stream (or stream *standard-output*))
           (head (with-output-to-string (frame)
                   (%loom-renderer-clear-presented-glyphs renderer frame)
                   (write-string
                    (cl-tty-kit:renderer-render
                     (%loom-renderer-cl-tty-renderer renderer)
                     :cursor cursor)
                    frame)
                   (%loom-renderer-overlay-glyphs renderer frame)))
           (tail (with-output-to-string (frame)
                   (%loom-renderer-overlay-links
                    renderer frame (plusp (length head)))
                   (%loom-renderer-overlay-images
                    renderer frame (plusp (length head)) visible-images))))
      (%loom-renderer-snapshot-glyphs renderer)
      (when (plusp (+ (length head) (length tail)))
        (when synchronized
          (write-string (cl-tty-kit:ansi-begin-synchronized-update)
                        output-stream))
        (write-string head output-stream)
        (write-string tail output-stream)
        (when synchronized
          (write-string (cl-tty-kit:ansi-end-synchronized-update)
                        output-stream)))
      (finish-output output-stream)))
    renderer)

(defun %loom-renderer-link-open (uri)
  (format nil "~C]8;;~A~C\\" (code-char 27) uri (code-char 27)))

(defun %loom-renderer-link-close ()
  (format nil "~C]8;;~C\\" (code-char 27) (code-char 27)))

(defun %loom-renderer-cell-advance (renderer cell glyph)
  "Return how many columns the screen CELL, or its GLYPH overlay, occupies.
A wide character already covers its spacer cell."
  (cond (glyph (%loom-renderer-glyph-width glyph))
        ((= 2 (loom-renderer-string-width
               renderer (string (cl-tty-kit:cell-char cell))))
         2)
        (t 1)))

(defun %loom-renderer-link-intact-p (renderer link)
  "True when the screen still shows the text LINK was recorded for, so a popup
drawn over the linked cells does not inherit the link."
  (let ((expected (%loom-renderer-link-text link)))
    (or (null expected)
        (let ((screen (cl-tty-kit:renderer-screen
                       (%loom-renderer-cl-tty-renderer renderer)))
              (glyphs (%loom-renderer-glyphs renderer))
              (y (%loom-renderer-link-y link))
              (index 0))
          (loop with column = (%loom-renderer-link-x link)
                with end = (+ column (%loom-renderer-link-width link))
                while (< column end)
                always (let* ((glyph (gethash
                                      (%loom-renderer-glyph-key renderer column y)
                                      glyphs))
                              (cell (cl-tty-kit:screen-cell screen column y)))
                         (prog1 (or glyph
                                    (and (< index (length expected))
                                         (char= (cl-tty-kit:cell-char cell)
                                                (char expected index))))
                           (incf index)
                           (incf column (%loom-renderer-cell-advance
                                         renderer cell glyph)))))))))

(defun %loom-renderer-write-link-cells (renderer link stream)
  "Rewrite LINK's cells inside an OSC 8 hyperlink, leaving their text and
style unchanged."
  (let ((screen (cl-tty-kit:renderer-screen
                 (%loom-renderer-cl-tty-renderer renderer)))
        (glyphs (%loom-renderer-glyphs renderer))
        (y (%loom-renderer-link-y link)))
    (write-string
     (cl-tty-kit:ansi-move-cursor
      (1+ y) (1+ (%loom-renderer-link-x link)))
     stream)
    (write-string (%loom-renderer-link-open (%loom-renderer-link-uri link))
                  stream)
    (loop with column = (%loom-renderer-link-x link)
          with end = (+ column (%loom-renderer-link-width link))
          while (< column end)
          do (let* ((glyph (gethash (%loom-renderer-glyph-key renderer column y)
                                    glyphs))
                    (cell (cl-tty-kit:screen-cell screen column y))
                    (style (if glyph
                               (%loom-renderer-glyph-style glyph)
                               (apply #'cl-tty-kit:style-ansi
                                      (cl-tty-kit:cell-style cell)))))
               (write-string style stream)
               (if glyph
                   (write-string (%loom-renderer-glyph-text glyph) stream)
                   (write-char (cl-tty-kit:cell-char cell) stream))
               (unless (zerop (length style))
                 (write-string (cl-tty-kit:ansi-reset-style) stream))
               (incf column (%loom-renderer-cell-advance renderer cell glyph))))
    (write-string (%loom-renderer-link-close) stream)))

(defun %loom-renderer-links-same-p (left right)
  (and (= (length left) (length right))
       (every (lambda (a b)
                (and (= (%loom-renderer-link-x a) (%loom-renderer-link-x b))
                     (= (%loom-renderer-link-y a) (%loom-renderer-link-y b))
                     (= (%loom-renderer-link-width a)
                        (%loom-renderer-link-width b))
                     (string= (%loom-renderer-link-uri a)
                              (%loom-renderer-link-uri b))))
              left right)))

(defun %loom-renderer-overlay-links (renderer stream screen-changed-p)
  "Rewrite every link region when the screen changed under them or the set of
regions differs from the last frame's; an idle frame writes nothing."
  (let ((links (%loom-renderer-links renderer))
        (presented (%loom-renderer-presented-links renderer)))
    (when (or screen-changed-p
              (not (%loom-renderer-links-same-p links presented)))
      (when links
        (write-string (cl-tty-kit:ansi-save-cursor) stream)
        (dolist (link links)
          (when (%loom-renderer-link-intact-p renderer link)
            (%loom-renderer-write-link-cells renderer link stream)))
        (write-string (cl-tty-kit:ansi-restore-cursor) stream)))
    (setf (%loom-renderer-presented-links renderer) links)))

(defun %loom-renderer-images-same-p (left right)
  (and (listp right)
       (= (length left) (length right))
       (every (lambda (a b)
                (and (= (%loom-renderer-image-x a) (%loom-renderer-image-x b))
                     (= (%loom-renderer-image-y a) (%loom-renderer-image-y b))
                     (eq (%loom-renderer-image-sequence a)
                         (%loom-renderer-image-sequence b))))
              left right)))

(defun %loom-renderer-image-clear-p (renderer image)
  "True when every cell under IMAGE is still the blank cell the frame began
with, so nothing was drawn over the image's rows."
  (let ((screen (cl-tty-kit:renderer-screen (%loom-renderer-cl-tty-renderer renderer)))
        (glyphs (%loom-renderer-glyphs renderer))
        (blank (%loom-renderer-blank-cell renderer))
        (x (%loom-renderer-image-x image))
        (y (%loom-renderer-image-y image)))
    (and blank
         (<= (+ x (%loom-renderer-image-columns image)) (loom-renderer-width renderer))
         (<= (+ y (%loom-renderer-image-rows image)) (loom-renderer-height renderer))
         (loop for row from y below (+ y (%loom-renderer-image-rows image))
               always (loop for column from x below (+ x (%loom-renderer-image-columns image))
                            always (and (not (gethash (%loom-renderer-glyph-key renderer column row)
                                                      glyphs))
                                        (let ((cell (cl-tty-kit:screen-cell screen column row)))
                                          (and (eql (cl-tty-kit:cell-char cell)
                                                    (cl-tty-kit:cell-char blank))
                                               (equalp (cl-tty-kit:cell-style cell)
                                                       (cl-tty-kit:cell-style blank))))))))))

(defun %loom-renderer-visible-images (renderer)
  "Return the recorded images that nothing was drawn over. A popup, the
minibuffer or any other overlap hides the whole image for that frame."
  (remove-if-not (lambda (image) (%loom-renderer-image-clear-p renderer image))
                 (%loom-renderer-images renderer)))

(defun %loom-renderer-sixel-stale-p (renderer visible)
  "True when the last frame drew a sixel image that this frame does not draw
the same way. Sixel pixels live in the cells, so only a full repaint removes them."
  (let ((presented (%loom-renderer-presented-images renderer)))
    (and (consp presented)
         (some (lambda (image) (eq (%loom-renderer-image-protocol image) :sixel))
               presented)
         (not (%loom-renderer-images-same-p visible presented)))))

(defun %loom-renderer-overlay-images (renderer stream screen-changed-p images)
  "Draw IMAGES, the recorded images nothing covers, over the cells of this
frame. Kitty images stay on screen until deleted, so they are rewritten (after
deleting the old ones) only when the set differs from the last frame's; sixel
images are rewritten whenever cells changed under them. An idle frame writes
nothing."
  (let* ((presented (%loom-renderer-presented-images renderer))
         (same-p (%loom-renderer-images-same-p images presented))
         (sixel-p (some (lambda (image)
                          (eq (%loom-renderer-image-protocol image) :sixel))
                        images)))
    (when (or (not same-p) (and screen-changed-p sixel-p))
      (when (%loom-renderer-kitty-emitted-p renderer)
        (format stream "~C_Ga=d,d=A~C\\" (code-char 27) (code-char 27)))
      (when images
        (write-string (cl-tty-kit:ansi-save-cursor) stream)
        (dolist (image images)
          (write-string (cl-tty-kit:ansi-move-cursor
                         (1+ (%loom-renderer-image-y image))
                         (1+ (%loom-renderer-image-x image)))
                        stream)
          (write-string (%loom-renderer-image-sequence image) stream)
          (when (eq (%loom-renderer-image-protocol image) :kitty)
            (setf (%loom-renderer-kitty-emitted-p renderer) t)))
        (write-string (cl-tty-kit:ansi-restore-cursor) stream)))
    (setf (%loom-renderer-presented-images renderer) images)))

(defun loom-renderer-clear-images (renderer)
  "Forget every image recorded on RENDERER. Returns RENDERER."
  (setf (%loom-renderer-images renderer) nil)
  renderer)

(defun loom-renderer-add-image (renderer x y columns rows protocol sequence)
  "Record that the terminal SEQUENCE of PROTOCOL, :KITTY or :SIXEL, draws an
image covering COLUMNS by ROWS cells from (X, Y). PRESENT writes it after the
cells, unless something was drawn over those cells. Returns RENDERER."
  (when (and (<= 0 x (1- (loom-renderer-width renderer)))
             (<= 0 y (1- (loom-renderer-height renderer))))
    (setf (%loom-renderer-images renderer)
          (append (%loom-renderer-images renderer)
                  (list (%make-loom-renderer-image x y columns rows protocol sequence)))))
  renderer)

(defun loom-renderer-clear-links (renderer)
  "Forget every hyperlink region recorded on RENDERER. Returns RENDERER."
  (setf (%loom-renderer-links renderer) nil)
  renderer)

(defun loom-renderer-add-link (renderer x y width uri &optional text)
  "Record that the WIDTH cells starting at (X, Y) are a hyperlink to URI.
The cells keep their text and style; PRESENT rewrites them inside an OSC 8
sequence. Cells outside the screen are clipped. When TEXT is given, the
link is written only while the screen still shows those characters, one per
cell (a wide character's spacer has none). Returns RENDERER."
  (let ((width (min width (- (loom-renderer-width renderer) x))))
    (when (and (<= 0 x) (<= 0 y) (< y (loom-renderer-height renderer))
               (plusp width))
      (push (%make-loom-renderer-link x y width uri text)
            (%loom-renderer-links renderer))))
  renderer)

(defun loom-renderer-file-uri (path)
  "Return the file:// URI for the absolute filesystem PATH, with every byte
outside the unreserved set and / percent-encoded and no host name."
  (with-output-to-string (output)
    (write-string "file://" output)
    (loop for octet across (sb-ext:string-to-octets path :external-format :utf-8)
          for character = (code-char octet)
          do (if (or (char<= #\a character #\z) (char<= #\A character #\Z)
                     (char<= #\0 character #\9)
                     (find character "-._~/"))
                 (write-char character output)
                 (format output "%~2,'0X" octet)))))

(defun %loom-renderer-frame-cells (renderer)
  (let* ((width (loom-renderer-width renderer))
         (height (loom-renderer-height renderer))
         (screen (cl-tty-kit:renderer-screen
                  (%loom-renderer-cl-tty-renderer renderer)))
         (glyphs (%loom-renderer-glyphs renderer))
         (cells (make-array (* width height))))
    (dotimes (y height cells)
      (let ((x 0))
        (loop while (< x width)
              for screen-cell = (cl-tty-kit:screen-cell screen x y)
              for overlay = (gethash (%loom-renderer-glyph-key renderer x y)
                                     glyphs)
              for glyph = (if overlay
                              (%loom-renderer-glyph-text overlay)
                              (string (cl-tty-kit:cell-char screen-cell)))
              for style = (cl-tty-kit:cell-style screen-cell)
              for advance = (if overlay
                                (%loom-renderer-glyph-width overlay)
                                (max 1 (%loom-renderer-grapheme-advance
                                        glyph x 8)))
              do (if (> (+ x advance) width)
                     (setf (aref cells (+ (* y width) x))
                           (list " " style))
                     (progn
                       (setf (aref cells (+ (* y width) x))
                             (list glyph style))
                       (loop for offset from 1 below advance
                             for continuation-cell =
                               (cl-tty-kit:screen-cell screen (+ x offset) y)
                             do (setf (aref cells (+ (* y width) x offset))
                                      (list nil
                                            (cl-tty-kit:cell-style
                                             continuation-cell))))))
              do (incf x (if (> (+ x advance) width) 1 advance)))))))

(defun %loom-renderer-frame-glyph-layout (text)
  (let* ((display-text
           (if (find (code-char 9) text)
               (nth-value 0 (%loom-renderer-expand-tabs text))
               text))
         (column 0)
         (glyphs nil)
         (widths nil))
    (dolist (grapheme (cl-tty-kit:string-graphemes display-text))
      (let ((advance
              (max 1 (%loom-renderer-grapheme-advance grapheme column 8))))
        (push grapheme glyphs)
        (push advance widths)
        (incf column advance)))
    (values (coerce (nreverse glyphs) 'vector)
            (coerce (nreverse widths) 'vector))))

(defun loom-renderer-load-frame-cells (renderer width height cells)
  (unless (and (= (loom-renderer-width renderer) width)
               (= (loom-renderer-height renderer) height)
               (= (length cells) (* width height)))
    (error "Frame cell dimensions do not match the renderer."))
  (loom-renderer-clear renderer)
  (let ((screen (cl-tty-kit:renderer-screen
                 (%loom-renderer-cl-tty-renderer renderer))))
    (dotimes (y height)
      (dotimes (x width)
        (destructuring-bind (glyph style)
            (aref cells (+ (* y width) x))
          (let* ((single-character-p
                   (and (stringp glyph) (= (length glyph) 1)))
                 (character (if single-character-p
                                (char glyph 0)
                                #\Space)))
            (if single-character-p
                (cl-tty-kit:screen-write-string screen x y glyph :style style)
                (cl-tty-kit:screen-put-cell
                 screen x y
                 (cl-tty-kit:make-cell :char character :style style)))
            (when (and (stringp glyph) (not single-character-p))
              (let ((glyph-width
                      (max 1 (%loom-renderer-grapheme-advance glyph x 8))))
                (when (<= (+ x glyph-width) width)
                  (setf (gethash (%loom-renderer-glyph-key renderer x y)
                                 (%loom-renderer-glyphs renderer))
                        (%make-loom-renderer-glyph
                         x y glyph glyph-width
                         (%loom-renderer-style-sequence style))))))))))
  renderer))
