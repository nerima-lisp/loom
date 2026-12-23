(in-package #:loom/test)

(defun %line-index-bytes (buffer)
  (sb-ext:primitive-object-size (loom/core/buffer::%buffer-line-index buffer)))

(defun %mean-cpu-milliseconds (count operation)
  (sb-ext:gc)
  (let ((start (get-internal-run-time)))
    (dotimes (index count)
      (funcall operation index))
    (/ (* 1000.0 (- (get-internal-run-time) start))
       internal-time-units-per-second
       count)))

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
                            (return offset)))))))
    (cl-weave:it-property
        "keeps line count, line starts, and positions equal to a recount"
        ((seed (cl-weave:gen-integer :min 1 :max 2147483647)))
      (let* ((text (format nil "ab~%~%cd~%"))
             (buffer (make-buffer :initial-content text))
             (insertions (list "a"
                               (string #\Newline)
                               (format nil "x~%y")
                               (format nil "~%~%")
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
            (expect (round-trip-failure buffer text) :to-equal nil))))
      t)))

(describe "line index cost and size"
  (it "keeps line-index updates local in a 400000-line buffer"
    (let* ((line-count 400000)
           (text (make-string (1- (* 2 line-count)) :initial-element #\x))
           (buffer nil))
      (loop for index from 1 below (length text) by 2
            do (setf (char text index) #\Newline))
      (setf buffer (make-buffer :initial-content text))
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
        (expect-recount)))))
