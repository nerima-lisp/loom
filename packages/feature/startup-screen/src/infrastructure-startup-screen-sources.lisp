(in-package #:loom/feature/startup-screen)

(defun %startup-screen-sources (recent recovery-counter)
  (let ((projects nil))
    (dolist (path recent)
      (let ((root (ignore-errors (loom/feature/project:project-find-root path))))
        (when (and root (not (member root projects :test (function equal))))
          (push root projects))))
    (let ((roots (nreverse projects)))
      (values (subseq roots 0 (min 5 (length roots)))
              (or (ignore-errors (funcall recovery-counter)) 0)
              (not
               (null
                (probe-file
                 (merge-pathnames ".loom/session/last.sexp"
                                  (user-homedir-pathname)))))))))

(eval-when (:load-toplevel :execute)
  (setf *startup-screen-source* (function %startup-screen-sources)))
