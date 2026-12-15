(in-package #:loom/feature/image)

(defconstant +max-file-octets+ (* 2 +max-inflated-octets+)
  "Largest PNG file read from disk.")

(defun read-image-file (native-path)
  "Read and decode the PNG file NATIVE-PATH, a string naming the file as the
operating system does. Return the PNG-IMAGE, or NIL and a reason when the path
is not a regular file, is too large, cannot be read, or is not an accepted PNG."
  (handler-case
      (let ((status (sb-posix:stat native-path)))
        (cond ((not (sb-posix:s-isreg (sb-posix:stat-mode status)))
               (values nil "not a regular file"))
              ((> (sb-posix:stat-size status) +max-file-octets+)
               (values nil "the file is larger than the limit"))
              (t
               (let* ((size (sb-posix:stat-size status))
                      (octets (make-array size :element-type '(unsigned-byte 8))))
                 (with-open-file (stream (sb-ext:parse-native-namestring native-path)
                                         :element-type '(unsigned-byte 8))
                   (unless (= size (read-sequence octets stream))
                     (return-from read-image-file (values nil "the file changed while it was read"))))
                 (decode-png octets)))))
    (error (condition)
      (values nil (format nil "~A" condition)))))
