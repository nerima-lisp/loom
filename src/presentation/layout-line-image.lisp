(in-package #:loom)

(defun %terminal-image-protocol ()
  "Return :KITTY or :SIXEL for the graphics protocol the startup probe found
the terminal to answer, or NIL when it answered neither."
  (let ((capabilities loom/feature/ui-report:*terminal-capabilities*))
    (when capabilities
      (cond ((eq (car (loom/feature/ui-report:capabilities-kitty-reply capabilities))
                 :ok)
             :kitty)
            ((loom/feature/ui-report:l3-enabled-p capabilities) :sixel)))))

(defun %layout-line-image (buffer line)
  "Return the image link target of BUFFER's visible LINE and its cached image."
  (when (member (buffer-major-mode buffer) '(:markdown :org))
    (loom/feature/image:buffer-line-image
     buffer (%layout-visible-line buffer line))))

(defun %layout-image-rows (buffer line width)
  "Return how many rows below LINE hold its image: the picture's rows when the
terminal can draw it, one row for the [image: path] text, and 0 for no link."
  (multiple-value-bind (target image) (%layout-line-image buffer line)
    (cond ((null target) 0)
          ((and image (%terminal-image-protocol))
           (nth-value 1 (loom/feature/image:image-cell-size image width)))
          (t 1))))

(defun %layout-visible-image-rows (buffer line width text-rows sub-row)
  "Return the image rows of LINE still on screen when the window starts at
SUB-ROW of a line whose text spans TEXT-ROWS rows."
  (max 0 (- (%layout-image-rows buffer line width)
            (max 0 (- sub-row text-rows)))))

(defun %layout-draw-line-image (renderer buffer line x y width available sub-row)
  "Draw LINE's image block at (X, Y) when all of it fits in AVAILABLE rows and
is not scrolled into; otherwise leave its rows blank. Return the rows used."
  (let ((rows (%layout-image-rows buffer line width)))
    (if (zerop rows)
        0
        (let* ((text-rows (length (%layout-line-segments renderer buffer line width)))
               (visible (%layout-visible-image-rows buffer line width text-rows sub-row)))
          (cond ((zerop visible) 0)
                ((and (= visible rows) (<= rows available))
                 (multiple-value-bind (target image) (%layout-line-image buffer line)
                   (let ((protocol (and image (%terminal-image-protocol))))
                     (if protocol
                         (multiple-value-bind (sequence columns image-rows)
                             (loom/feature/image:image-terminal-sequence
                              image protocol width
                              (loom/feature/ui-report:capabilities-theme
                               loom/feature/ui-report:*terminal-capabilities*))
                           (loom-renderer-add-image
                            renderer x y columns image-rows protocol sequence))
                         (loom-renderer-write-string
                          renderer x y
                          (loom-renderer-truncate-string
                           renderer (format nil "[image: ~A]" target) width)
                          :style (loom/feature/face:%face-style :syntax-comment)))))
                 rows)
                (t (min visible available)))))))
