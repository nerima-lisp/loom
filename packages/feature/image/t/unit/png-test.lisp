(in-package #:loom/test)

(defun %png-test-u32 (value)
  (let ((octets (make-array 4 :element-type '(unsigned-byte 8))))
    (dotimes (i 4 octets)
      (setf (aref octets i) (ldb (byte 8 (* 8 (- 3 i))) value)))))

(defun %png-test-concat (&rest parts)
  (apply #'concatenate '(simple-array (unsigned-byte 8) (*)) parts))

(defun %png-test-octets (&rest values)
  (make-array (length values) :element-type '(unsigned-byte 8) :initial-contents values))

(defun %png-test-chunk (type data &key crc)
  (let ((type-octets (map '(simple-array (unsigned-byte 8) (*)) #'char-code type)))
    (%png-test-concat
     (%png-test-u32 (length data)) type-octets data
     (%png-test-u32 (or crc (deflate-kit:crc32 (%png-test-concat type-octets data)))))))

(defparameter *png-test-signature* (%png-test-octets 137 80 78 71 13 10 26 10))

(defun %png-test-file (width height raw &key (color-type 6) (depth 8) (interlace 0)
                                           extra-chunks idat-crc (compress t))
  "A PNG file whose scanline data is RAW, a filter octet before each row."
  (%png-test-concat
   *png-test-signature*
   (%png-test-chunk "IHDR" (%png-test-concat (%png-test-u32 width) (%png-test-u32 height)
                                             (%png-test-octets depth color-type 0 0 interlace)))
   (apply #'%png-test-concat extra-chunks)
   (%png-test-chunk "IDAT" (if compress (deflate-kit:zlib-encode raw) raw) :crc idat-crc)
   (%png-test-chunk "IEND" (%png-test-octets))))

(defun %png-test-rows (&rest rows)
  "Concatenate ROWS, each a list whose first element is the filter octet."
  (apply #'%png-test-concat (mapcar (lambda (row) (apply #'%png-test-octets row)) rows)))

(defun %png-test-pixels (image)
  (coerce (loom/feature/image:png-image-pixels image) 'list))

(defun %png-test-rejects (octets fragment)
  (multiple-value-bind (image reason) (loom/feature/image:decode-png octets)
    (expect image :to-be nil)
    (expect (and reason (search fragment reason) t) :to-be t)))

(describe "PNG decoding"
  (it "decodes a 2x2 truecolor image with alpha to RGBA"
    (let ((image (loom/feature/image:decode-png
                  (%png-test-file 2 2 (%png-test-rows '(0 1 2 3 4 5 6 7 8) '(0 9 10 11 12 13 14 15 16))))))
      (expect (loom/feature/image:png-image-width image) :to-equal 2)
      (expect (loom/feature/image:png-image-height image) :to-equal 2)
      (expect (%png-test-pixels image) :to-equal '(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16))))

  (it "restores every scanline filter"
    ;; A 3x4 RGB image, one row per filter type. The rows are written already
    ;; filtered; the expected pixels are worked out by hand from the PNG rules.
    (let* ((raw (%png-test-rows
                 '(0 10 20 30 40 50 60 70 80 90)
                 '(1 10 20 30 5 5 5 5 5 5)
                 '(2 1 1 1 2 2 2 3 3 3)
                 '(3 0 0 0 0 0 0 0 0 0)
                 '(4 0 0 0 0 0 0 0 0 0)))
           (image (loom/feature/image:decode-png (%png-test-file 3 5 raw :color-type 2))))
      (expect (loom/feature/image:png-image-height image) :to-equal 5)
      (let ((pixels (%png-test-pixels image)))
        ;; row 0 unfiltered, alpha 255
        (expect (subseq pixels 0 12) :to-equal '(10 20 30 255 40 50 60 255 70 80 90 255))
        ;; row 1 Sub: each octet adds the one 3 octets to its left
        (expect (subseq pixels 12 24) :to-equal '(10 20 30 255 15 25 35 255 20 30 40 255))
        ;; row 2 Up: adds the octet above
        (expect (subseq pixels 24 36) :to-equal '(11 21 31 255 17 27 37 255 23 33 43 255))
        ;; row 3 Average of left and above, row 4 Paeth, both over the rows above
        (expect (subseq pixels 36 48) :to-equal '(5 10 15 255 11 18 26 255 17 25 34 255))
        (expect (subseq pixels 48 60) :to-equal '(5 10 15 255 11 18 26 255 17 25 34 255)))))

  (it "reads 1-bit grayscale, 4-bit palette, gray with alpha and 16-bit images"
    (let ((gray (loom/feature/image:decode-png
                 (%png-test-file 8 1 (%png-test-rows '(0 #b10100000)) :color-type 0 :depth 1))))
      (expect (loop for i from 0 below 8 collect (nth (* 4 i) (%png-test-pixels gray)))
              :to-equal '(255 0 255 0 0 0 0 0)))
    (let ((palette (loom/feature/image:decode-png
                    (%png-test-file 2 1 (%png-test-rows '(0 #x01))
                                    :color-type 3 :depth 4
                                    :extra-chunks (list (%png-test-chunk "PLTE" (%png-test-octets 9 8 7 1 2 3))
                                                        (%png-test-chunk "tRNS" (%png-test-octets 255 40)))))))
      (expect (%png-test-pixels palette) :to-equal '(9 8 7 255 1 2 3 40)))
    (let ((gray-alpha (loom/feature/image:decode-png
                       (%png-test-file 1 1 (%png-test-rows '(0 100 50)) :color-type 4))))
      (expect (%png-test-pixels gray-alpha) :to-equal '(100 100 100 50)))
    (let ((deep (loom/feature/image:decode-png
                 (%png-test-file 1 1 (%png-test-rows '(0 #x12 #x34 #x56 #x78 #x9a #xbc #xde #xf0))
                                 :color-type 6 :depth 16))))
      (expect (%png-test-pixels deep) :to-equal '(#x12 #x56 #x9a #xde))))

  (it "treats the tRNS colour key of an RGB image as transparent"
    (let ((image (loom/feature/image:decode-png
                  (%png-test-file 2 1 (%png-test-rows '(0 1 2 3 4 5 6)) :color-type 2
                                  :extra-chunks (list (%png-test-chunk "tRNS" (%png-test-octets 0 1 0 2 0 3)))))))
      (expect (%png-test-pixels image) :to-equal '(1 2 3 0 4 5 6 255))))

  (it "rejects a wrong signature, a JPEG and a truncated file"
    (let ((good (%png-test-file 1 1 (%png-test-rows '(0 1 2 3 4)))))
      (%png-test-rejects (%png-test-octets 255 216 255 224 0 16 74 70 73 70) "signature")
      (%png-test-rejects (subseq good 0 (- (length good) 5)) "chunk")
      (%png-test-rejects (%png-test-octets) "signature")))

  (it "rejects a chunk whose CRC does not match"
    (let ((file (%png-test-file 1 1 (%png-test-rows '(0 1 2 3 4)) :idat-crc 12345)))
      (%png-test-rejects file "CRC")))

  (it "rejects pixel data that disagrees with the header"
    (%png-test-rejects (%png-test-file 2 2 (%png-test-rows '(0 1 2 3 4 5 6 7 8))) "shorter")
    (%png-test-rejects (%png-test-file 1 1 (%png-test-octets 1 2 3) :compress nil) "inflated")
    (%png-test-rejects (%png-test-file 1 1 (%png-test-rows '(9 1 2 3 4))) "filter"))

  (it "rejects an unknown interlace method, bad pixel formats and a palette image without a palette"
    (%png-test-rejects (%png-test-file 1 1 (%png-test-rows '(0 1 2 3 4)) :interlace 2) "interlace")
    (%png-test-rejects (%png-test-file 1 1 (%png-test-rows '(0 1 2 3 4)) :color-type 2 :depth 4)
                       "unsupported")
    (%png-test-rejects (%png-test-file 1 1 (%png-test-rows '(0 0)) :color-type 3) "palette"))

  (it "stops an image that inflates past what its header declares"
    ;; The header says 1x1; the zlib stream holds 20MB of zeros. Inflation must
    ;; stop at the declared size, not at the end of the stream.
    (let ((bomb (deflate-kit:zlib-encode (make-array (* 20 1024 1024)
                                                     :element-type '(unsigned-byte 8)
                                                     :initial-element 0))))
      (%png-test-rejects (%png-test-file 1 1 bomb :compress nil) "inflated")))

  (it "rejects scanlines over 16MB inflated before inflating them"
    ;; 4097 x 1025 RGBA is 16.8MB of scanlines; the file has no pixel data at all.
    (let ((file (%png-test-concat
                 *png-test-signature*
                 (%png-test-chunk "IHDR" (%png-test-concat (%png-test-u32 4097) (%png-test-u32 1025)
                                                           (%png-test-octets 8 6 0 0 0)))
                 (%png-test-chunk "IEND" (%png-test-octets)))))
      (%png-test-rejects file "larger than the limit"))
    ;; 16-bit RGBA, 2049 x 1024: 8.4MB of pixels but 16.8MB of scanlines.
    (let ((file (%png-test-concat
                 *png-test-signature*
                 (%png-test-chunk "IHDR" (%png-test-concat (%png-test-u32 2049) (%png-test-u32 1024)
                                                           (%png-test-octets 16 6 0 0 0)))
                 (%png-test-chunk "IEND" (%png-test-octets)))))
      (%png-test-rejects file "larger than the limit")))

  (it "measures the 16MB limit on the inflated scanlines, not on the RGBA pixels"
    ;; 2049 x 2049 8-bit grayscale inflates to 4.2MB but decodes to 16.8MB of RGBA.
    (let* ((raw (make-array (* 2049 (1+ 2049)) :element-type '(unsigned-byte 8)
                                               :initial-element 0))
           (image (loom/feature/image:decode-png (%png-test-file 2049 2049 raw :color-type 0))))
      (expect (loom/feature/image:png-image-width image) :to-equal 2049)
      (expect (loom/feature/image:png-image-height image) :to-equal 2049)
      (expect (length (loom/feature/image:png-image-pixels image)) :to-equal (* 2049 2049 4))))

  (it "rejects an image of more pixels than the limit whatever its scanlines inflate to"
    ;; 1-bit grayscale, 4097 x 2049: 1MB of scanlines, 8.4M pixels.
    (let ((file (%png-test-concat
                 *png-test-signature*
                 (%png-test-chunk "IHDR" (%png-test-concat (%png-test-u32 4097) (%png-test-u32 2049)
                                                           (%png-test-octets 1 0 0 0 0)))
                 (%png-test-chunk "IEND" (%png-test-octets)))))
      (%png-test-rejects file "more pixels"))))

(defun %png-test-adam7-3x3 (&key (last-pass t))
  "A 3x3 8-bit grayscale Adam7 image whose pixel (X, Y) is 10Y + X + 1. Passes
1, 4, 5, 6 and 7 hold data; 2 and 3 are empty for this size. Pass 7 uses the
Sub filter."
  (%png-test-file 3 3
                  (apply #'%png-test-concat
                         (append (list (%png-test-rows '(0 1)
                                                       '(0 3)
                                                       '(0 21 23)
                                                       '(0 2) '(0 22)))
                                 (when last-pass
                                   (list (%png-test-rows '(1 11 1 1))))))
                  :color-type 0 :interlace 1))

(describe "Adam7 interlaced PNG decoding"
  (it "places the pixels of the seven passes at their original positions"
    (let ((image (loom/feature/image:decode-png (%png-test-adam7-3x3))))
      (expect (loom/feature/image:png-image-width image) :to-equal 3)
      (expect (loom/feature/image:png-image-height image) :to-equal 3)
      (expect (%png-test-pixels image)
              :to-equal (loop for value in '(1 2 3 11 12 13 21 22 23)
                              append (list value value value 255)))))

  (it "decodes a 1x1 interlaced image"
    (let ((image (loom/feature/image:decode-png
                  (%png-test-file 1 1 (%png-test-rows '(0 9 8 7 6)) :interlace 1))))
      (expect (%png-test-pixels image) :to-equal '(9 8 7 6))))

  (it "rejects an interlaced image whose last pass is missing"
    (%png-test-rejects (%png-test-adam7-3x3 :last-pass nil) "shorter"))

  (it "rejects an interlaced image with an unknown filter in a later pass"
    (%png-test-rejects
     (%png-test-file 1 2 (%png-test-rows '(0 5) '(7 6)) :color-type 0 :interlace 1)
     "filter")))

(describe "image sizing"
  (it "keeps a small image at its size and shrinks a large one to the window"
    (let ((small (loom/feature/image:decode-png (%png-test-file 2 2 (%png-test-rows '(0 1 2 3 4 5 6 7 8) '(0 1 2 3 4 5 6 7 8))))))
      (expect (multiple-value-list (loom/feature/image:image-cell-size small 80))
              :to-equal '(1 1 2 2)))
    (let* ((wide (%png-test-file 400 100 (apply #'%png-test-concat
                                                (loop repeat 100
                                                      collect (%png-test-concat (%png-test-octets 0)
                                                                                (make-array 1600 :element-type '(unsigned-byte 8)
                                                                                                 :initial-element 7)))))))
      (let ((image (loom/feature/image:decode-png wide)))
        ;; 20 columns allow 160 pixels across, so 400x100 becomes 160x40.
        (expect (multiple-value-list (loom/feature/image:image-cell-size image 20))
                :to-equal '(20 3 160 40))
        ;; 80 columns allow 640 pixels, but ten rows allow only 160 pixels high.
        (expect (multiple-value-list (loom/feature/image:image-cell-size image 80))
                :to-equal '(50 7 400 100))))
    (let* ((tall (%png-test-file 100 400 (apply #'%png-test-concat
                                                (loop repeat 400
                                                      collect (%png-test-concat (%png-test-octets 0)
                                                                                (make-array 400 :element-type '(unsigned-byte 8)
                                                                                                :initial-element 7)))))))
      (let ((image (loom/feature/image:decode-png tall)))
        (expect (multiple-value-list (loom/feature/image:image-cell-size image 80))
                :to-equal '(5 10 40 160))))))
