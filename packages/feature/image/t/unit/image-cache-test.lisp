(in-package #:loom/test)

(defun %image-cache-test-write (path octets)
  (with-open-file (stream path :direction :output :if-exists :supersede
                               :element-type '(unsigned-byte 8))
    (write-sequence octets stream)))

(defun %image-cache-test-buffer (directory name mode text)
  (let ((buffer (make-buffer :name name :path (namestring (merge-pathnames name directory)))))
    (loom/core/buffer:buffer-set-major-mode buffer mode)
    (loom/core/buffer:buffer-insert-string buffer text)
    buffer))

(defun %image-cache-test-png (width height)
  (%png-test-file width height
                  (apply #'%png-test-concat
                         (loop repeat height
                               collect (%png-test-concat (%png-test-octets 0)
                                                         (make-array (* 4 width)
                                                                     :element-type '(unsigned-byte 8)
                                                                     :initial-element 9))))))

(defmacro %with-image-cache-directory ((var) &body body)
  `(let ((,var (uiop:ensure-directory-pathname
                (merge-pathnames (format nil "loom-image-test-~36R/" (random (expt 36 8) (make-random-state t)))
                                 (uiop:temporary-directory)))))
     (ensure-directories-exist ,var)
     (unwind-protect (progn ,@body)
       (uiop:delete-directory-tree ,var :validate t :if-does-not-exist :ignore))))

(describe "per-buffer image cache"
  (it "decodes linked PNG files when a buffer is loaded and answers later lookups without reading"
    (%with-image-cache-directory (directory)
      (%image-cache-test-write (merge-pathnames "dot.png" directory) (%image-cache-test-png 2 2))
      (%image-cache-test-write (merge-pathnames "bad.png" directory)
                               (%png-test-file 1 1 (%png-test-rows '(0 1 2 3 4)) :idat-crc 1))
      (let ((buffer (%image-cache-test-buffer
                     directory "cache-doc.md" :markdown
                     (format nil "![dot](dot.png)~%text~%![bad](bad.png)~%![gone](gone.png)~%"))))
        (loom/feature/image:load-buffer-images buffer)
        (delete-file (merge-pathnames "dot.png" directory))
        (multiple-value-bind (target image) (loom/feature/image:buffer-line-image buffer "![dot](dot.png)")
          (expect target :to-equal "dot.png")
          (expect (loom/feature/image:png-image-width image) :to-equal 2))
        (multiple-value-bind (target image) (loom/feature/image:buffer-line-image buffer "![bad](bad.png)")
          (expect target :to-equal "bad.png")
          (expect image :to-be nil))
        (multiple-value-bind (target image) (loom/feature/image:buffer-line-image buffer "![gone](gone.png)")
          (expect target :to-equal "gone.png")
          (expect image :to-be nil))
        (expect (multiple-value-list (loom/feature/image:buffer-line-image buffer "text")) :to-equal '(nil))
        (delete-file (merge-pathnames "bad.png" directory)))))

  (it "keeps a link that was typed after the last load unresolved until the next load"
    (%with-image-cache-directory (directory)
      (%image-cache-test-write (merge-pathnames "late.png" directory) (%image-cache-test-png 3 3))
      (let ((buffer (%image-cache-test-buffer directory "late-doc.md" :markdown (format nil "text~%"))))
        (loom/feature/image:load-buffer-images buffer)
        (multiple-value-bind (target image) (loom/feature/image:buffer-line-image buffer "![l](late.png)")
          (expect target :to-equal "late.png")
          (expect image :to-be nil))
        (loom/core/buffer:buffer-insert-string buffer "![l](late.png)")
        (loom/feature/image:load-buffer-images buffer)
        (expect (loom/feature/image:png-image-width
                 (nth-value 1 (loom/feature/image:buffer-line-image buffer "![l](late.png)")))
                :to-equal 3)
        (delete-file (merge-pathnames "late.png" directory)))))

  (it "reads nothing for a buffer without a file or in another mode"
    (let ((plain (make-buffer :name "no-file"))
          (text-buffer (make-buffer :name "notes.txt" :path "/nonexistent/notes.txt")))
      (loom/core/buffer:buffer-set-major-mode plain :markdown)
      (loom/core/buffer:buffer-set-major-mode text-buffer :text)
      (loom/feature/image:load-buffer-images plain)
      (loom/feature/image:load-buffer-images text-buffer)
      (expect (multiple-value-list (loom/feature/image:buffer-line-image plain "![a](a.png)")) :to-equal '(nil))
      (expect (multiple-value-list (loom/feature/image:buffer-line-image text-buffer "![a](a.png)"))
              :to-equal '(nil))))

  (it "refuses a linked path that is not a regular file"
    (let ((buffer (make-buffer :name "fifo-doc.md" :path "/tmp/fifo-doc.md")))
      (loom/core/buffer:buffer-set-major-mode buffer :markdown)
      (loom/core/buffer:buffer-insert-string buffer "![n](/dev/null)")
      (multiple-value-bind (image reason) (loom/feature/image::read-image-file "/dev/null")
        (expect image :to-be nil)
        (expect reason :to-equal "not a regular file")))))
