(in-package #:loom/feature/image)

(defconstant +max-inflated-octets+ (* 16 1024 1024)
  "Largest zlib output, the inflated scanlines, accepted from a PNG file.")

(defconstant +max-pixels+ (* 8 1024 1024)
  "Most pixels accepted. The decoder keeps RGBA, so this bounds one decoded
image to 32MB however small its inflated scanlines are (a 1-bit image of 16MB
would otherwise decode to half a gigabyte).")

(deftype octets () '(simple-array (unsigned-byte 8) (*)))

(defstruct (png-image (:constructor %make-png-image (width height pixels))
                      (:copier nil))
  "A decoded PNG: PIXELS holds WIDTH x HEIGHT RGBA octets, row by row.
SEQUENCES memoizes the terminal escape sequences built from it."
  (width 1 :type (integer 1 *) :read-only t)
  (height 1 :type (integer 1 *) :read-only t)
  (pixels nil :type octets :read-only t)
  (sequences (make-hash-table :test #'equal) :type hash-table :read-only t))

(define-condition png-rejected (error)
  ((reason :initarg :reason :reader png-rejected-reason)))

(defun %reject (reason)
  (error 'png-rejected :reason reason))

(defparameter +png-signature+
  (make-array 8 :element-type '(unsigned-byte 8)
                :initial-contents '(137 80 78 71 13 10 26 10)))

(declaim (inline %u32))
(defun %u32 (octets index)
  (declare (type octets octets) (type fixnum index))
  (logior (ash (aref octets index) 24)
          (ash (aref octets (+ index 1)) 16)
          (ash (aref octets (+ index 2)) 8)
          (aref octets (+ index 3))))

(defun %read-chunks (octets)
  "Return the (TYPE START END) of each chunk of OCTETS up to IEND, after
checking every chunk's CRC."
  (let ((length (length octets))
        (position 8)
        (chunks nil))
    (loop
      (when (> (+ position 12) length)
        (%reject "the file ends inside a chunk"))
      (let* ((size (%u32 octets position))
             (data-start (+ position 8))
             (data-end (+ data-start size))
             (next (+ data-end 4)))
        (when (> next length)
          (%reject "a chunk runs past the end of the file"))
        (unless (= (%u32 octets data-end)
                   (deflate-kit:crc32 octets :start (+ position 4) :end data-end))
          (%reject "a chunk CRC does not match"))
        (let ((type (map 'string #'code-char
                         (subseq octets (+ position 4) data-start))))
          (push (list type data-start data-end) chunks)
          (when (string= type "IEND")
            (return (nreverse chunks))))
        (setf position next)))))

(defun %valid-depth-p (color-type depth)
  (member depth (case color-type
                  (0 '(1 2 4 8 16))
                  (3 '(1 2 4 8))
                  ((2 4 6) '(8 16)))))

(defun %channels (color-type)
  (ecase color-type (0 1) (2 3) (3 1) (4 2) (6 4)))

(declaim (inline %sample))
(defun %sample (raw base depth channels x channel)
  "Return the CHANNEL-th sample of pixel X of the scanline at BASE."
  (declare (type octets raw) (type fixnum base depth channels x channel)
           (optimize (speed 3) (safety 1)))
  (case depth
    (8 (aref raw (+ base (* x channels) channel)))
    (16 (let ((index (+ base (* 2 (+ (* x channels) channel)))))
          (logior (ash (aref raw index) 8) (aref raw (1+ index)))))
    (t (let* ((bit (* x depth))
              (octet (aref raw (+ base (ash bit -3)))))
         (ldb (byte depth (- 8 depth (logand bit 7))) octet)))))

(defun %paeth (a b c)
  (declare (type (unsigned-byte 8) a b c) (optimize (speed 3) (safety 1)))
  (let* ((p (- (+ a b) c))
         (pa (abs (- p a)))
         (pb (abs (- p b)))
         (pc (abs (- p c))))
    (cond ((and (<= pa pb) (<= pa pc)) a)
          ((<= pb pc) b)
          (t c))))

(defun %unfilter (raw offset height stride bpp)
  "Undo the per-scanline filters of the HEIGHT scanlines of RAW that begin at
OFFSET, in place. Each scanline is a filter octet followed by STRIDE octets."
  (declare (type octets raw) (type fixnum offset height stride bpp)
           (optimize (speed 3) (safety 1)))
  (dotimes (row height)
    (let* ((start (+ offset (* row (1+ stride))))
           (filter (aref raw start))
           (base (1+ start))
           (prior (- base (1+ stride))))
      (declare (type fixnum start base prior))
      (flet ((left (i) (if (>= i bpp) (aref raw (- (+ base i) bpp)) 0))
             (up (i) (if (plusp row) (aref raw (+ prior i)) 0))
             (up-left (i) (if (and (plusp row) (>= i bpp))
                              (aref raw (- (+ prior i) bpp))
                              0)))
        (declare (inline left up up-left))
        (case filter
          (0)
          (1 (dotimes (i stride)
               (setf (aref raw (+ base i))
                     (logand 255 (+ (aref raw (+ base i)) (left i))))))
          (2 (dotimes (i stride)
               (setf (aref raw (+ base i))
                     (logand 255 (+ (aref raw (+ base i)) (up i))))))
          (3 (dotimes (i stride)
               (setf (aref raw (+ base i))
                     (logand 255 (+ (aref raw (+ base i))
                                    (ash (+ (left i) (up i)) -1))))))
          (4 (dotimes (i stride)
               (setf (aref raw (+ base i))
                     (logand 255 (+ (aref raw (+ base i))
                                    (%paeth (left i) (up i) (up-left i)))))))
          (t (%reject "a scanline has an unknown filter type")))))))

(defun %to-octet (value depth)
  (declare (type fixnum value depth) (optimize (speed 3) (safety 1)))
  (case depth
    (8 value)
    (16 (ash value -8))
    (t (floor (* value 255) (1- (ash 1 depth))))))

(defun %fill-pixels (pixels width raw offset pass-width pass-height x0 y0 dx dy
                     color-type depth palette transparency)
  "Convert the unfiltered PASS-WIDTH by PASS-HEIGHT scanlines of RAW that begin
at OFFSET to RGBA and store them in PIXELS, a WIDTH-wide image, with pixel
(X, Y) of the pass at (X0 + X*DX, Y0 + Y*DY). PALETTE is the PLTE data of a
palette image and TRANSPARENCY the tRNS data, either may be NIL."
  (declare (type octets pixels raw)
           (type fixnum width offset pass-width pass-height x0 y0 dx dy color-type depth)
           (optimize (speed 3) (safety 1)))
  (let* ((channels (%channels color-type))
         (stride (ceiling (* pass-width channels depth) 8))
         (palette-size (if palette (floor (length (the octets palette)) 3) 0))
         (key (when (and transparency (member color-type '(0 2)))
                (let ((octets transparency))
                  (declare (type octets octets))
                  (if (= color-type 0)
                      (when (>= (length octets) 2)
                        (list (logior (ash (aref octets 0) 8) (aref octets 1))))
                      (when (>= (length octets) 6)
                        (loop for i from 0 below 6 by 2
                              collect (logior (ash (aref octets i) 8)
                                              (aref octets (1+ i))))))))))
    (declare (type fixnum channels stride palette-size))
    (dotimes (y pass-height)
      (let ((base (+ offset 1 (* y (1+ stride))))
            (row-start (* (+ y0 (* y dy)) width)))
        (declare (type fixnum base row-start))
        (dotimes (x pass-width)
          (flet ((s (channel) (%sample raw base depth channels x channel)))
            (declare (inline s))
            (let ((r 0) (g 0) (b 0) (a 255))
              (declare (type fixnum r g b a))
              (ecase color-type
                (0 (let ((v (s 0)))
                     (setf r (%to-octet v depth) g r b r)
                     (when (and key (= v (the fixnum (first key)))) (setf a 0))))
                (2 (let ((vr (s 0)) (vg (s 1)) (vb (s 2)))
                     (setf r (%to-octet vr depth) g (%to-octet vg depth)
                           b (%to-octet vb depth))
                     (when (and key (= vr (the fixnum (first key)))
                                (= vg (the fixnum (second key)))
                                (= vb (the fixnum (third key))))
                       (setf a 0))))
                (3 (let ((index (s 0)))
                     (when (>= index palette-size)
                       (%reject "a pixel names a palette entry that does not exist"))
                     (let ((palette palette))
                       (declare (type octets palette))
                       (setf r (aref palette (* 3 index))
                             g (aref palette (+ (* 3 index) 1))
                             b (aref palette (+ (* 3 index) 2))))
                     (when (and transparency
                                (< index (length (the octets transparency))))
                       (setf a (aref (the octets transparency) index)))))
                (4 (setf r (%to-octet (s 0) depth) g r b r
                         a (%to-octet (s 1) depth)))
                (6 (setf r (%to-octet (s 0) depth) g (%to-octet (s 1) depth)
                         b (%to-octet (s 2) depth) a (%to-octet (s 3) depth))))
              (let ((out (* 4 (+ row-start x0 (* x dx)))))
                (declare (type fixnum out))
                (setf (aref pixels out) r
                      (aref pixels (+ out 1)) g
                      (aref pixels (+ out 2)) b
                      (aref pixels (+ out 3)) a)))))))
    pixels))

(defun %chunk-data (octets chunk)
  (subseq octets (second chunk) (third chunk)))

(defun %join-chunk-data (octets chunks)
  (let ((joined (make-array (loop for chunk in chunks
                                  sum (- (third chunk) (second chunk)))
                            :element-type '(unsigned-byte 8)))
        (position 0))
    (dolist (chunk chunks joined)
      (replace joined octets :start1 position
                             :start2 (second chunk) :end2 (third chunk))
      (incf position (- (third chunk) (second chunk))))))

(defparameter +adam7-passes+
  '((0 0 8 8) (4 0 8 8) (0 4 4 8) (2 0 4 4) (0 2 2 4) (1 0 2 2) (0 1 1 2))
  "The (X0 Y0 DX DY) of each Adam7 pass.")

(defun %image-passes (width height interlace)
  "Return the (X0 Y0 DX DY PASS-WIDTH PASS-HEIGHT) of each non-empty pass of an
image: one covering everything, or the Adam7 passes."
  (if (zerop interlace)
      (list (list 0 0 1 1 width height))
      (loop for (x0 y0 dx dy) in +adam7-passes+
            for pass-width = (ceiling (- width x0) dx)
            for pass-height = (ceiling (- height y0) dy)
            when (and (plusp pass-width) (plusp pass-height))
              collect (list x0 y0 dx dy pass-width pass-height))))

(defun %decode (octets)
  (unless (and (>= (length octets) 8)
               (equalp (subseq octets 0 8) +png-signature+))
    (%reject "the file does not start with the PNG signature"))
  (let* ((chunks (%read-chunks octets))
         (header (first chunks)))
    (unless (and header (string= (first header) "IHDR")
                 (= (- (third header) (second header)) 13))
      (%reject "the first chunk is not a valid IHDR"))
    (let* ((start (second header))
           (width (%u32 octets start))
           (height (%u32 octets (+ start 4)))
           (depth (aref octets (+ start 8)))
           (color-type (aref octets (+ start 9)))
           (interlace (aref octets (+ start 12))))
      (unless (and (<= 1 width #x7fffffff) (<= 1 height #x7fffffff))
        (%reject "the image has no area"))
      (unless (and (member color-type '(0 2 3 4 6)) (%valid-depth-p color-type depth)
                   (zerop (aref octets (+ start 10)))
                   (zerop (aref octets (+ start 11))))
        (%reject "the header names an unsupported pixel format"))
      (unless (<= interlace 1)
        (%reject "the header names an unknown interlace method"))
      (when (> (* width height) +max-pixels+)
        (%reject "the image has more pixels than the limit"))
      (let* ((channels (%channels color-type))
             (passes (%image-passes width height interlace))
             (expected (loop for (nil nil nil nil pass-width pass-height) in passes
                             sum (* pass-height
                                    (1+ (ceiling (* pass-width channels depth) 8)))))
             (palette nil)
             (transparency nil)
             (idat-chunks nil))
        (when (> expected +max-inflated-octets+)
          (%reject "the inflated image is larger than the limit"))
        (dolist (chunk (rest chunks))
          (let ((type (first chunk)))
            (cond ((string= type "PLTE") (setf palette (%chunk-data octets chunk)))
                  ((string= type "tRNS") (setf transparency (%chunk-data octets chunk)))
                  ((string= type "IDAT") (push chunk idat-chunks)))))
        (when (null idat-chunks)
          (%reject "the image has no pixel data"))
        (when (and (= color-type 3)
                   (or (null palette) (zerop (floor (length palette) 3))))
          (%reject "a palette image has no palette"))
        (let ((raw (coerce (deflate-kit:zlib-decode
                            (%join-chunk-data octets (nreverse idat-chunks))
                            :max-output expected)
                           'octets)))
          (unless (= (length raw) expected)
            (%reject "the pixel data is shorter than the header says"))
          (let ((pixels (make-array (* width height 4) :element-type '(unsigned-byte 8)))
                (offset 0))
            (loop for (x0 y0 dx dy pass-width pass-height) in passes
                  for stride = (ceiling (* pass-width channels depth) 8)
                  do (%unfilter raw offset pass-height stride
                                (max 1 (ceiling (* channels depth) 8)))
                     (%fill-pixels pixels width raw offset pass-width pass-height
                                   x0 y0 dx dy color-type depth palette transparency)
                     (incf offset (* pass-height (1+ stride))))
            (%make-png-image width height pixels)))))))

(defun decode-png (octets)
  "Decode the PNG file OCTETS to a PNG-IMAGE. Return NIL and a reason string
when OCTETS are not a PNG this decoder accepts: a wrong signature or CRC, a
pixel format it does not handle, an image of more than +MAX-PIXELS+ pixels, or
pixel data that inflates to more than +MAX-INFLATED-OCTETS+."
  (handler-case (values (%decode (coerce octets 'octets)) nil)
    (png-rejected (condition) (values nil (png-rejected-reason condition)))
    (error (condition)
      (values nil (format nil "the pixel data cannot be inflated: ~A" condition)))))
