(in-package #:loom/feature/image)

(defconstant +cell-pixel-width+ 8
  "Pixel width assumed for one terminal cell. It is smaller than the cells of
common terminals, so an image sized from it never overflows its rows.")

(defconstant +cell-pixel-height+ 16
  "Pixel height assumed for one terminal cell.")

(defconstant +max-image-rows+ 10
  "Most rows an image may occupy below its link.")

(defun image-cell-size (image max-columns)
  "Return the COLUMNS, ROWS, PIXEL-WIDTH and PIXEL-HEIGHT IMAGE occupies when it
is shrunk, keeping its proportions, to fit MAX-COLUMNS cells wide and
+MAX-IMAGE-ROWS+ rows high. An image already small enough keeps its size."
  (let* ((width (png-image-width image))
         (height (png-image-height image))
         (limit-width (* (max 1 max-columns) +cell-pixel-width+))
         (limit-height (* +max-image-rows+ +cell-pixel-height+))
         (pixel-width width)
         (pixel-height height))
    (when (or (> width limit-width) (> height limit-height))
      (let ((scale (min (/ limit-width width) (/ limit-height height))))
        (setf pixel-width (max 1 (round (* width scale)))
              pixel-height (max 1 (round (* height scale))))))
    (values (ceiling pixel-width +cell-pixel-width+)
            (ceiling pixel-height +cell-pixel-height+)
            pixel-width
            pixel-height)))

(defun scale-pixels (pixels width height new-width new-height)
  "Return the RGBA octets of PIXELS, WIDTH by HEIGHT, averaged down to
NEW-WIDTH by NEW-HEIGHT, neither larger than the source."
  (declare (type octets pixels) (type fixnum width height new-width new-height)
           (optimize (speed 3) (safety 1)))
  (if (and (= width new-width) (= height new-height))
      pixels
      (let ((scaled (make-array (* new-width new-height 4)
                                :element-type '(unsigned-byte 8))))
        (dotimes (y new-height scaled)
          (let ((y0 (floor (* y height) new-height))
                (y1 (max (1+ (floor (* y height) new-height))
                         (floor (* (1+ y) height) new-height))))
            (declare (type fixnum y0 y1))
            (dotimes (x new-width)
              (let ((x0 (floor (* x width) new-width))
                    (x1 (max (1+ (floor (* x width) new-width))
                             (floor (* (1+ x) width) new-width)))
                    (red 0) (green 0) (blue 0) (alpha 0))
                (declare (type fixnum x0 x1 red green blue alpha))
                (loop for sy of-type fixnum from y0 below y1
                      do (loop for sx of-type fixnum from x0 below x1
                               for index of-type fixnum = (* 4 (+ (* sy width) sx))
                               do (incf red (aref pixels index))
                                  (incf green (aref pixels (+ index 1)))
                                  (incf blue (aref pixels (+ index 2)))
                                  (incf alpha (aref pixels (+ index 3)))))
                (let ((count (* (- x1 x0) (- y1 y0)))
                      (out (* 4 (+ (* y new-width) x))))
                  (declare (type fixnum count out))
                  (setf (aref scaled out) (floor red count)
                        (aref scaled (+ out 1)) (floor green count)
                        (aref scaled (+ out 2)) (floor blue count)
                        (aref scaled (+ out 3)) (floor alpha count))))))))))

(defun pixels-over-background (pixels background)
  "Return the RGB octets of the RGBA PIXELS laid over BACKGROUND, 0 for black
or 255 for white."
  (declare (type octets pixels) (type (unsigned-byte 8) background)
           (optimize (speed 3) (safety 1)))
  (let* ((count (floor (length pixels) 4))
         (rgb (make-array (* count 3) :element-type '(unsigned-byte 8))))
    (dotimes (i count rgb)
      (let ((alpha (aref pixels (+ (* 4 i) 3))))
        (dotimes (channel 3)
          (setf (aref rgb (+ (* 3 i) channel))
                (floor (+ (* (aref pixels (+ (* 4 i) channel)) alpha)
                          (* background (- 255 alpha)))
                       255)))))))
