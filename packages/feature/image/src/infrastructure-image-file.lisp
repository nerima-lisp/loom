(in-package #:loom/feature/image)

(defconstant +max-file-octets+ (* 2 +max-inflated-octets+)
  "Largest PNG file read from disk.")

(defun read-image-file (native-path)
  "Read and decode the PNG file NATIVE-PATH, a string naming the file as the
operating system does. Return the PNG-IMAGE, or NIL and a reason when the path
is not a regular file, is too large, cannot be read, or is not an accepted PNG."
  (handler-case
      (if (not (eq (host-kit:file-metadata-kind
                    (host-kit:file-metadata (sb-ext:parse-native-namestring native-path)))
                   :regular-file))
          (values nil "not a regular file")
          (with-open-file (stream (sb-ext:parse-native-namestring native-path)
                                  :element-type '(unsigned-byte 8))
            (let ((size (file-length stream)))
              (if (> size +max-file-octets+)
                  (values nil "the file is larger than the limit")
                  (let ((octets (make-array size :element-type '(unsigned-byte 8))))
                    (if (= size (read-sequence octets stream))
                        (decode-png octets)
                        (values nil "the file changed while it was read")))))))
    (error (condition)
      (values nil (format nil "~A" condition)))))

(setf *image-reader* (function read-image-file))
