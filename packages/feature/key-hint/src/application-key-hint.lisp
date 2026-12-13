(in-package #:loom/feature/key-hint)

(defvar *hint-session* nil)
(defvar *hint-entries* nil)

(progn
  (defvar *key-hint-input-serial* 0)
  (defun key-hint-input-serial () *key-hint-input-serial*)
  (defun %observe-key-input (session event kind)
    (declare (ignore session event kind))
    (incf *key-hint-input-serial*)
    :pass)
  (eval-when (:load-toplevel :execute)
    (loom/core/editor-session:register-session-hook :key-input :feature/key-hint #'%observe-key-input)))
(defun hide-key-hint ()
  (setf *hint-session* nil *hint-entries* nil))

(defun %key-label (descriptor)
  (format nil "~{~A~}~A"
          (mapcar (lambda (modifier)
                    (case modifier (:control "C-") (:meta "M-") (:alt "M-")
                      (:shift "S-") (otherwise (format nil "~A-" modifier))))
                  (car descriptor))
          (let ((key (cdr descriptor)))
            (if (characterp key) (string key) (string-downcase (symbol-name key))))))

(defun show-key-hint (session keymap sequence)
  (setf *hint-session* session
        *hint-entries*
        (sort (mapcar (lambda (entry)
                        (format nil "~{~A~^ ~}  ~A"
                                (mapcar #'%key-label (car entry)) (cdr entry)))
                      (loom/core/command:keymap-continuations keymap sequence))
              #'string<)))

(defun %render-key-hint (session snapshot)
  (when (and (eq session *hint-session*) *hint-entries*)
    (let* ((width (loom/core/editor-session:frame-snapshot-width snapshot))
           (height (loom/core/editor-session:frame-snapshot-height snapshot))
           (max-rows (min (floor height 3) (1- height)))
           (column-width (min width (+ 2 (reduce #'max *hint-entries* :key #'length))))
           (columns (max 1 (floor width column-width)))
           (capacity (* max-rows columns))
           (count (length *hint-entries*))
           (visible (if (> count capacity) (max 0 (1- capacity)) count))
           (items (subseq *hint-entries* 0 visible))
           (rows (if (plusp capacity) (ceiling (min capacity count) columns) 0))
           (style (loom/feature/face:%face-style :key-hint)))
      (when (and (plusp capacity) (> count capacity))
        (setf items (append items (list (format nil "+~D more" (- count visible))))))
      (loop for row below rows
            for start = (* row columns)
            for text = (with-output-to-string (out)
                         (loop for item in (subseq items start (min (length items) (+ start columns)))
                               for index from 0
                               for limit = (if (= index (1- columns)) column-width (max 1 (- column-width 2)))
                               do (write-string (subseq item 0 (min limit (length item))) out)
                                  (when (and (< index (1- columns))
                                             (< (+ start index 1) (length items)))
                                    (write-string (make-string (- column-width (min limit (length item))) :initial-element #\Space) out))))
            for y = (+ (- height 1 rows) row)
            append (list (loom/core/editor-session:make-render-operation
                          :text 0 y (make-string width :initial-element #\Space) :style style)
                         (loom/core/editor-session:make-render-operation :text 0 y text :style style))))))

(eval-when (:load-toplevel :execute)
  (loom/core/editor-session:register-session-hook :render :feature/key-hint #'%render-key-hint))
