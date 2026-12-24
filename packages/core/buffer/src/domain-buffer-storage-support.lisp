(in-package #:loom/core/buffer)

(defun %set-buffer-pieces (buffer pieces)
  ;; Build both vectors before publishing them with the new immutable piece list.
  (let* ((count (length pieces))
         (vector (make-array count))
         (starts (make-array count :element-type 'fixnum))
         (offset 0))
    (loop for piece in pieces
          for index from 0
          do (setf (svref vector index) piece
                   (aref starts index) offset)
             (incf offset (%piece-length piece)))
    (setf (%buffer-pieces buffer) pieces
          (%buffer-piece-vector buffer) vector
          (%buffer-piece-starts buffer) starts))
  buffer)

(defun %piece-index-at-offset (buffer offset)
  (let ((starts (%buffer-piece-starts buffer))
        (low 0)
        (high (length (%buffer-piece-vector buffer))))
    (loop while (< low high)
          for middle = (floor (+ low high) 2)
          do (if (<= (aref starts middle) offset)
                 (setf low (1+ middle))
                 (setf high middle)))
    (1- low)))


(defun %line-index-offset (buffer line)
  "Return the text offset where LINE starts.
Lines before the gap store that offset. Lines after it are right-aligned in
the vector and store their distance from the end of the text, so an edit at
the gap leaves every stored value valid."
  (declare (type fixnum line))
  (let ((starts (%buffer-line-index buffer)))
    (if (< line (%buffer-line-index-gap buffer))
        (aref starts line)
        (- (%buffer-text-length buffer)
           (aref starts (+ line (- (length starts)
                                   (%buffer-line-count buffer))))))))

(defun %line-index-capacity (line-count)
  (max +line-index-minimum-capacity+
       (+ line-count (ceiling line-count 8))))

(defun %initialize-line-index (buffer text)
  (let* ((line-count (1+ (count #\Newline text)))
         (starts (make-array (%line-index-capacity line-count)
                             :element-type 'fixnum :initial-element 0)))
    (loop with line of-type fixnum = 0
          for character across text
          for offset of-type fixnum from 1
          when (char= character #\Newline)
            do (incf line)
               (setf (aref starts line) offset))
    (setf (%buffer-line-index buffer) starts
          (%buffer-line-index-gap buffer) line-count
          (%buffer-line-count buffer) line-count
          (%buffer-text-length buffer) (length text)))
  buffer)

(defun %move-line-index-gap (buffer line)
  "Move the gap so that exactly the lines before LINE precede it."
  (declare (type fixnum line))
  (let* ((starts (%buffer-line-index buffer))
         (gap (%buffer-line-index-gap buffer))
         (shift (- (length starts) (%buffer-line-count buffer)))
         (text-length (%buffer-text-length buffer)))
    (declare (type (simple-array fixnum (*)) starts)
             (type fixnum gap shift text-length))
    (loop for index of-type fixnum from gap below line
          do (setf (aref starts index)
                   (- text-length (aref starts (+ index shift)))))
    (loop for index of-type fixnum downfrom (1- gap) to line
          do (setf (aref starts (+ index shift))
                   (- text-length (aref starts index))))
    (setf (%buffer-line-index-gap buffer) line)))

(defun %fit-line-index (buffer line-count)
  "Reallocate the index when LINE-COUNT overflows it or leaves it too sparse.
Above the minimum capacity, the two thresholds bound the vector to eleven bytes
per line plus its header, and make the copy cost constant per line added or
removed."
  (let* ((old (%buffer-line-index buffer))
         (old-capacity (length old)))
    (unless (<= line-count
                old-capacity
                (max +line-index-minimum-capacity+
                     (floor (* 11 line-count) 8)))
      (let* ((gap (%buffer-line-index-gap buffer))
             (tail (- (%buffer-line-count buffer) gap))
             (capacity (%line-index-capacity line-count))
             (new (make-array capacity
                              :element-type 'fixnum :initial-element 0)))
        (replace new old :end2 gap)
        (replace new old :start1 (- capacity tail)
                         :start2 (- old-capacity tail))
        (setf (%buffer-line-index buffer) new)))))

(defun %update-line-index-after-insert (buffer line offset text)
  (let* ((first-new-line (1+ line))
         (added (count #\Newline text))
         (new-count (+ (%buffer-line-count buffer) added)))
    (%move-line-index-gap buffer first-new-line)
    (%fit-line-index buffer new-count)
    (loop with starts = (%buffer-line-index buffer)
          with new-line of-type fixnum = first-new-line
          for character across text
          for position of-type fixnum from (1+ offset)
          when (char= character #\Newline)
            do (setf (aref starts new-line) position)
               (incf new-line))
    (setf (%buffer-line-index-gap buffer) (+ first-new-line added)
          (%buffer-line-count buffer) new-count)
    (incf (%buffer-text-length buffer) (length text))))

(defun %update-line-index-after-delete (buffer start-line end-line length)
  (let ((kept (1+ start-line))
        (new-count (- (%buffer-line-count buffer) (- end-line start-line))))
    (%move-line-index-gap buffer
                          (max kept (min (%buffer-line-index-gap buffer)
                                         (1+ end-line))))
    (setf (%buffer-line-index-gap buffer) kept
          (%buffer-line-count buffer) new-count)
    (decf (%buffer-text-length buffer) length)
    (%fit-line-index buffer new-count)))

(defun %record-buffer-change (buffer line)
  (incf (%buffer-version buffer))
  (setf (aref (%buffer-changed-lines buffer)
              (mod (%buffer-version buffer) +buffer-change-history-size+))
        line))


(defun %piece-source-text (buffer piece)
  (ecase (%piece-source piece)
    (:original (%buffer-original buffer))
    (:add (%buffer-add-buffer buffer))))

(defun %pieces-text (buffer)
  (let ((text (make-string (reduce #'+ (%buffer-pieces buffer)
                                   :key #'%piece-length)))
        (offset 0))
    (dolist (piece (%buffer-pieces buffer) text)
      (replace text (%piece-source-text buffer piece)
               :start1 offset
               :start2 (%piece-start piece)
               :end2 (+ (%piece-start piece) (%piece-length piece)))
      (incf offset (%piece-length piece)))))
