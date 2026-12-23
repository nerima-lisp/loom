(in-package #:loom/test)

(defun %line-index-bytes (buffer)
  (sb-ext:primitive-object-size (loom/core/buffer::%buffer-line-index buffer)))

(defun %split-model-lines (text)
  (loop for start = 0 then (1+ newline)
        for newline = (position #\Newline text :start start)
        collect (subseq text start newline)
        while newline))

(defun %mean-cpu-milliseconds (count operation)
  (sb-ext:gc)
  (let ((start (get-internal-run-time)))
    (dotimes (index count)
      (funcall operation index))
    (/ (* 1000.0 (- (get-internal-run-time) start))
       internal-time-units-per-second
       count)))

(defun %make-two-character-line-buffer (line-count)
  (let ((text (make-string (1- (* 2 line-count)) :initial-element #\x)))
    (loop for index from 1 below (length text) by 2
          do (setf (char text index) #\Newline))
    (make-buffer :initial-content text)))

(defun %line-index-operation-means (line-count)
  "Return an alist of mean CPU milliseconds per edit at the start of a buffer."
  (let ((buffer (%make-two-character-line-buffer line-count)))
    (flet ((mean (operation)
             (%mean-cpu-milliseconds 200
                                     (lambda (index)
                                       (declare (ignore index))
                                       (funcall operation))))
           (edit (operation)
             (buffer-record-undo-boundary buffer)
             (funcall operation)))
      (buffer-set-point buffer 0 0)
      (edit (lambda () (buffer-insert-string buffer "a")))
      (loop for (label operation)
              in (list
                  (list "insert"
                        (lambda ()
                          (edit (lambda () (buffer-insert-string buffer "a")))))
                  (list "newline"
                        (lambda ()
                          (edit (lambda ()
                                  (buffer-insert-string
                                   buffer (string #\Newline))))))
                  (list "delete"
                        (lambda ()
                          (edit (lambda () (buffer-delete-char buffer)))))
                  (list "undo" (lambda () (buffer-undo buffer :continue-p t)))
                  (list "redo" (lambda () (buffer-redo buffer))))
            collect (cons label (mean operation))))))

(describe "line index against a text-only model"
  (labels ((round-trip-failure (buffer text)
             (loop for offset from 0 to (length text)
                   do (multiple-value-bind (line column)
                          (%model-position-at text offset)
                        (let ((position (buffer-offset-position buffer offset)))
                          (unless (and (= line (buffer-position-line position))
                                       (= column (buffer-position-column position))
                                       (= offset (buffer-position-offset
                                                  buffer line column)))
                            (return offset))))))
           (overlong-column-accepted-line (buffer text)
             (loop for line from 0
                   for content in (%split-model-lines text)
                   when (handler-case
                            (buffer-position-offset
                             buffer line (1+ (length content)))
                          (error () nil))
                     return line)))
    (cl-weave:it-property
        "keeps line count, line starts, and positions equal to a recount"
        ((seed (cl-weave:gen-integer :min 1 :max 2147483647)))
      (let* ((text (format nil "aあb~%~%c~Cd~%" (code-char #x2028)))
             (buffer (make-buffer :initial-content text))
             (insertions (list "a"
                               (string #\Newline)
                               (format nil "x~%y")
                               (format nil "~%~%")
                               (format nil "あ~%~Cい" (code-char #x2028))
                               (make-string 24 :initial-element #\Newline)))
             (state seed)
             (undo nil)
             (redo nil))
        (labels ((pick (limit)
                   (multiple-value-bind (value next-state)
                       (%model-random-index state limit)
                     (setf state next-state)
                     value))
                 (edit (offset removed inserted)
                   (multiple-value-bind (line column)
                       (%model-position-at text offset)
                     (buffer-record-undo-boundary buffer)
                     (if (plusp removed)
                         (multiple-value-bind (end-line end-column)
                             (%model-position-at text (+ offset removed))
                           (buffer-delete-region buffer line column
                                                 end-line end-column))
                         (progn
                           (buffer-set-point buffer line column)
                           (buffer-insert-string buffer inserted))))
                   (push text undo)
                   (setf redo nil
                         text (concatenate 'string
                                           (subseq text 0 offset)
                                           inserted
                                           (subseq text (+ offset removed))))))
          (dotimes (step 24)
            (declare (ignorable step))
            (ecase (pick 5)
              ((0 1)
               (edit (pick (1+ (length text))) 0
                     (nth (pick (length insertions)) insertions)))
              (2
               (when (plusp (length text))
                 (let ((offset (pick (length text))))
                   (edit offset (1+ (pick (- (length text) offset))) ""))))
              (3
               (buffer-undo buffer)
               (when undo
                 (let ((previous (pop undo)))
                   (push text undo)
                   (push text redo)
                   (setf text previous))))
              (4
               (buffer-redo buffer)
               (when redo
                 (push text undo)
                 (setf text (pop redo)))))
            (expect (buffer-text buffer) :to-equal text)
            (expect (buffer-line-count buffer) :to-equal (%model-line-count text))
            (expect (%indexed-line-starts buffer)
                    :to-equal (%model-line-starts text))
            (expect (round-trip-failure buffer text) :to-equal nil)
            (expect (overlong-column-accepted-line buffer text)
                    :to-equal nil))))
      t)))

(describe "line index cost and size"
  (it "keeps line-index updates local in a 400000-line buffer"
    (let* ((line-count 400000)
           (buffer (%make-two-character-line-buffer line-count)))
      (labels ((expect-mean (label limit count operation)
                 (let ((mean (%mean-cpu-milliseconds count operation)))
                   (format t "~&LINE-INDEX-COST ~A mean-ms=~,4F limit-ms=~D~%"
                           label mean limit)
                   (expect (<= mean limit) :to-be-truthy)))
               (edit (operation)
                 (buffer-record-undo-boundary buffer)
                 (funcall operation))
               (insert-at-edge (tail-p)
                 (buffer-set-point buffer
                                   (if tail-p (1- (buffer-line-count buffer)) 0)
                                   0)
                 (edit (lambda () (buffer-insert-string buffer "a"))))
               (expect-size ()
                 (let ((bytes (%line-index-bytes buffer))
                       (lines (buffer-line-count buffer)))
                   (format t "~&LINE-INDEX-SIZE lines=~D bytes=~D~%" lines bytes)
                   (expect (<= bytes (* 12 lines)) :to-be-truthy)))
               (expect-recount ()
                 (let ((current (buffer-text buffer)))
                   (expect (buffer-line-count buffer)
                           :to-equal (%model-line-count current))
                   (expect (mismatch (%indexed-line-starts buffer)
                                     (%model-line-starts current))
                           :to-equal nil))))
        (expect (buffer-line-count buffer) :to-equal line-count)
        (expect (<= (%line-index-bytes buffer) 4800000) :to-be-truthy)
        (insert-at-edge nil)
        (expect-mean "insert" 1 200
                     (lambda (index)
                       (declare (ignore index))
                       (edit (lambda () (buffer-insert-string buffer "a")))))
        (expect-mean "newline" 1 200
                     (lambda (index)
                       (declare (ignore index))
                       (edit (lambda ()
                               (buffer-insert-string buffer (string #\Newline))))))
        (let ((lines-before-deletion (buffer-line-count buffer)))
          (expect lines-before-deletion :to-equal (+ line-count 200))
          (expect-mean "delete" 1 200
                       (lambda (index)
                         (declare (ignore index))
                         (edit (lambda () (buffer-delete-char buffer)))))
          (let ((lines-after-deletion (buffer-line-count buffer)))
            (expect lines-after-deletion :to-equal (- lines-before-deletion 100))
            (expect-mean "undo" 1 200
                         (lambda (index)
                           (declare (ignore index))
                           (buffer-undo buffer :continue-p t)))
            (expect (buffer-line-count buffer) :to-equal lines-before-deletion)
            (expect-mean "redo" 1 200
                         (lambda (index)
                           (declare (ignore index))
                           (buffer-redo buffer)))
            (expect (buffer-line-count buffer) :to-equal lines-after-deletion)))
        (insert-at-edge t)
        (expect-mean "alternate" 10 120
                     (lambda (index) (insert-at-edge (oddp index))))
        (expect-size)
        (expect-recount)
        (buffer-set-point buffer 0 0)
        (edit (lambda ()
                (buffer-insert-string
                 buffer (make-string 60000 :initial-element #\Newline))))
        (expect-size)
        (expect-recount)
        (buffer-undo buffer)
        (buffer-delete-region buffer 0 0 200000 0)
        (expect-size)
        (expect-recount))))
  (it "keeps line-index update cost independent of the line count"
    (loop for (label . small) in (%line-index-operation-means 4000)
          for (nil . large) in (%line-index-operation-means 400000)
          for limit = (* 10 (max small 0.001))
          do (format t "~&LINE-INDEX-SCALING ~A small-ms=~,4F large-ms=~,4F limit-ms=~,4F~%"
                     label small large limit)
             (expect (<= large limit) :to-be-truthy))))
