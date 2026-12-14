(in-package #:loom/feature/session)

(defun %session-nonnegative-integer-p (value)
  (and (integerp value) (<= 0 value)))

(defun %session-nonempty-string-p (value)
  (and (stringp value)
       (string/= value "")))

(defun %session-optional-string-p (value)
  (or (null value)
      (%session-nonempty-string-p value)))

(defun %session-mark-valid-p (line column)
  (or (not (or line column))
      (and (%session-nonnegative-integer-p line)
           (%session-nonnegative-integer-p column))))

(defun %session-split-ratio-valid-p (node)
  "True when split NODE carries no ratio or a rational strictly between 0 and 1."
  (or (= (length node) 4)
      (let ((ratio (fifth node)))
        (and (= (length node) 5) (typep ratio 'rational) (< 0 ratio 1)))))
