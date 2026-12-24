(in-package #:loom/feature/files)

#+sbcl
(defmacro %with-native-file-descriptor ((fd path flags &optional mode) &body body)
  `(let ((,fd (sb-posix:open (%native-namestring ,path) ,flags ,@(when mode `(,mode)))))
     (unwind-protect
          (progn
            ,@body)
       (when ,fd
         (ignore-errors (sb-posix:close ,fd))))))

#+sbcl (progn
  (defun %native-read-file-octets (path)
    (%with-native-file-descriptor (fd path sb-posix:o-rdonly)
      (let* ((file-size (sb-posix:stat-size (sb-posix:fstat fd)))
             (stream (sb-sys:make-fd-stream
                      fd
                      :input t
                      :element-type '(unsigned-byte 8))))
        (setf fd nil)
        (unwind-protect
             (let* ((capacity (1+ (max 8192 file-size)))
                    (output (make-array capacity
                                        :element-type '(unsigned-byte 8)
                                        :adjustable t
                                        :fill-pointer capacity))
                    (probe (make-array 1 :element-type '(unsigned-byte 8)))
                    (used 0))
               (loop
                 (when (= used (length output))
                   (when (zerop (read-sequence probe stream))
                     (return))
                   (let ((new-capacity (max 8192 (* 2 (length output)))))
                     (setf output
                           (adjust-array output new-capacity
                                         :fill-pointer new-capacity)))
                   (setf (aref output used) (aref probe 0))
                   (incf used))
                 (let ((end (read-sequence output stream
                                           :start used
                                           :end (length output))))
                   (when (= end used)
                     (return))
                   (setf used end)))
               (setf (fill-pointer output) used)
               output)
          (close stream)))))

  (defun %native-file-matches-octets-p (path octets)
    "Return true when PATH holds exactly OCTETS, reading it in small chunks."
    (declare (type (simple-array (unsigned-byte 8) (*)) octets))
    (%with-native-file-descriptor (fd path sb-posix:o-rdonly)
      (let ((stream (sb-sys:make-fd-stream
                     fd
                     :input t
                     :element-type '(unsigned-byte 8)))
            (chunk (make-array 65536 :element-type '(unsigned-byte 8))))
        (setf fd nil)
        (unwind-protect
             (loop with offset of-type fixnum = 0
                   for count of-type fixnum = (read-sequence chunk stream)
                   until (zerop count)
                   do (let ((end (+ offset count)))
                        (when (or (> end (length octets))
                                  (loop for index of-type fixnum from offset below end
                                        for chunk-index of-type fixnum from 0
                                          thereis (/= (aref octets index)
                                                      (aref chunk chunk-index))))
                          (return nil))
                        (setf offset end))
                   finally (return (= offset (length octets))))
          (close stream)))))

  (defun %native-read-file (path)
    (nth-value 0 (%decode-file-octets (%native-read-file-octets path)))))

#+sbcl (progn
  (defun %native-write-file-octets (path octets)
    (%with-native-file-descriptor
        (fd path (logior sb-posix:o-wronly
                         sb-posix:o-creat
                         sb-posix:o-trunc) #o666)
      (let ((stream (sb-sys:make-fd-stream
                     fd
                     :output t
                     :element-type (quote (unsigned-byte 8)))))
        (setf fd nil)
        (unwind-protect
             (progn
               (write-sequence octets stream)
               (finish-output stream))
          (close stream)))))

  (defun %native-write-file (path content)
    (%native-write-file-octets
     path
     (%encode-file-text
      content
      (%make-file-format :encoding :utf-8 :newline :lf :bom-p nil)))))
