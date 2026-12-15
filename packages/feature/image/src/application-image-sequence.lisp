(in-package #:loom/feature/image)

(defun image-terminal-sequence (image protocol max-columns &optional (theme :dark))
  "Return the terminal escape sequence that draws IMAGE with PROTOCOL, :KITTY or
:SIXEL, shrunk to fit MAX-COLUMNS cells and +MAX-IMAGE-ROWS+ rows, with the
COLUMNS and ROWS it covers. The sequence is built once per size and returned
as the same string afterwards. Sixel has no alpha, so the image is laid over
black, or over white when THEME is :LIGHT."
  (multiple-value-bind (columns rows pixel-width pixel-height)
      (image-cell-size image max-columns)
    (let* ((key (list protocol pixel-width pixel-height (and (eq protocol :sixel) theme)))
           (table (png-image-sequences image))
           (sequence
             (or (gethash key table)
                 (setf (gethash key table)
                       (let ((scaled (scale-pixels (png-image-pixels image)
                                                   (png-image-width image)
                                                   (png-image-height image)
                                                   pixel-width pixel-height)))
                         (ecase protocol
                           (:kitty (cl-tty-kit:ansi-kitty-image
                                    scaled pixel-width pixel-height :format 32))
                           (:sixel (cl-tty-kit:format-sixel
                                    (pixels-over-background
                                     scaled (if (eq theme :light) 255 0))
                                    pixel-width pixel-height))))))))
      (values sequence columns rows))))
