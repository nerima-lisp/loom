(in-package #:loom/test)

(defparameter *large-save-heap-megabytes* 512)
(defparameter *large-save-file-octets* 8000000)
(defparameter *large-save-timeout-seconds* 35)
(defparameter *large-save-child-path*
  (asdf:system-relative-pathname
   "loom-feature-files/test" "t/integration/large-file-save-child.lisp"))

(defun %large-save-octets (text newline)
  "Encode TEXT as UTF-8, writing each line feed as NEWLINE."
  (sb-ext:string-to-octets
   (with-output-to-string (output)
     (loop for character across text
           do (if (char= character #\Newline)
                  (write-string newline output)
                  (write-char character output))))
   :external-format :utf-8))

(defun %large-save-file-contents (newline)
  "Return distinct 50-octet lines, about one percent of them non-ASCII."
  (let* ((width 50)
         (count (floor *large-save-file-octets* width))
         (contents (make-array (* count width)
                               :element-type '(unsigned-byte 8)
                               :initial-element (char-code #\x)))
         (ending (%large-save-octets (string #\Newline) newline))
         (wide (%large-save-octets "日本語" newline)))
    (dotimes (index count contents)
      (let ((start (* index width)))
        (loop with number = index
              for offset from 7 downto 0
              do (multiple-value-bind (rest digit) (floor number 10)
                   (setf (aref contents (+ start offset)) (+ 48 digit)
                         number rest)))
        (when (zerop (mod index 100))
          (replace contents wide :start1 (+ start 9)))
        (replace contents ending
                 :start1 (- (+ start width) (length ending)))))))

(defun %join-octets (&rest parts)
  (apply #'concatenate '(simple-array (unsigned-byte 8) (*)) parts))

(defun %octet-mismatch (path expected)
  "Return the first index where PATH differs from EXPECTED, or NIL."
  (let ((actual (%read-test-file-octets path)))
    (declare (type (simple-array (unsigned-byte 8) (*)) actual expected))
    (mismatch actual expected)))

(defun %large-save-source-registry ()
  "Locate every system this image loaded, however its registry was set up."
  `(:source-registry
    ,@(mapcar (lambda (directory) `(:directory ,directory))
              (remove-duplicates
               (loop for name in (asdf:registered-systems)
                     for file = (asdf:system-source-file (asdf:registered-system name))
                     when file
                       collect (namestring
                                (uiop:pathname-directory-pathname file)))
               :test #'string=))
    :inherit-configuration))

(defun %run-large-save-child (directory scenario first-text
                              &key (second-text "") (size-limit 0))
  "Run SCENARIO in an SBCL whose heap does not depend on this image or loom."
  ;; Linux limits one process argument to 128 KiB, so the text goes in a file.
  (host-kit:write-file-string first-text (merge-pathnames "first-edit.txt" directory))
  (let* ((started (get-internal-real-time))
         (result
           (host-kit:run-program
            (namestring sb-ext:*runtime-pathname*)
            (list "--dynamic-space-size"
                  (format nil "~DMB" *large-save-heap-megabytes*)
                  "--disable-ldb" "--lose-on-corruption"
                  "--noinform" "--no-sysinit" "--no-userinit" "--non-interactive"
                  "--eval" "(require :asdf)"
                  "--eval" (format nil "(asdf:initialize-source-registry '~S)"
                                   (%large-save-source-registry))
                  "--eval" "(asdf:load-system \"loom-feature-files\")"
                  "--load" (namestring *large-save-child-path*)
                  "--eval"
                  (format nil "(loom/feature/files::%run-large-file-save-child ~S ~S ~S ~D)"
                          scenario (namestring directory)
                          second-text size-limit))
            :timeout *large-save-timeout-seconds*))
         (exit-code (host-kit:process-result-exit-code result)))
    (format t "~&LARGE-SAVE-COST ~A octets=~D seconds=~,2F limit-seconds=~D~%"
            scenario *large-save-file-octets*
            (/ (- (get-internal-real-time) started)
               (float internal-time-units-per-second 1d0))
            *large-save-timeout-seconds*)
    (unless (eql exit-code 0)
      (let ((errors (host-kit:process-result-stderr result)))
        (format t "~&LARGE-SAVE-CHILD ~A exit=~A timed-out=~A~%~A~%"
                scenario exit-code
                (host-kit:process-result-timed-out-p result)
                (subseq errors 0 (min 1500 (length errors))))))
    (values exit-code (host-kit:process-result-stdout result))))

(defun %large-save-heap-line ()
  (format nil "heap=~D" (* *large-save-heap-megabytes* 1024 1024)))

(defun %expect-large-file-saved-twice (newline)
  (host-kit:with-temporary-directory (directory)
    (let* ((path (merge-pathnames "big.txt" directory))
           (first-text (format nil "first edit~%"))
           (second-text (format nil "second edit~%"))
           (first-save (%join-octets (%large-save-octets first-text newline)
                                     (%large-save-file-contents newline))))
      (%write-test-file-octets path (%large-save-file-contents newline))
      (multiple-value-bind (exit-code output)
          (%run-large-save-child directory :save-twice first-text
                                 :second-text second-text)
        (expect exit-code :to-equal 0)
        (expect output :to-contain (%large-save-heap-line))
        (expect output :to-contain "first SAVED modified=NIL")
        (expect output :to-contain "second SAVED modified=NIL")
        (expect (%octet-mismatch (merge-pathnames "first-save.txt" directory)
                                 first-save)
                :to-be nil)
        (expect (%octet-mismatch
                 path
                 (%join-octets first-save
                               (%large-save-octets second-text newline)))
                :to-be nil)))))

(describe "large file saves in a fixed heap"
  (it "saves a large LF file twice in a fixed heap"
    (cl-weave:expect-assertions 6)
    (%expect-large-file-saved-twice (string #\Newline)))

  (it "saves a large CRLF file twice in a fixed heap"
    (cl-weave:expect-assertions 6)
    (%expect-large-file-saved-twice (coerce '(#\Return #\Newline) 'string)))

  (it "refuses to save over a large file changed by one byte on disk"
    (cl-weave:expect-assertions 5)
    (host-kit:with-temporary-directory (directory)
      (let* ((path (merge-pathnames "big.txt" directory))
             (newline (string #\Newline))
             (text (format nil "edit~%"))
             (original (%large-save-file-contents newline))
             (external (copy-seq original)))
        (setf (aref external (- (length external) 2)) (char-code #\!))
        (%write-test-file-octets path original)
        (multiple-value-bind (exit-code output)
            (%run-large-save-child directory :external-change text)
          (expect exit-code :to-equal 0)
          (expect output :to-contain (%large-save-heap-line))
          (expect output :to-contain "first CHANGED-ON-DISK modified=T")
          (expect (%octet-mismatch path external) :to-be nil)
          (expect (%octet-mismatch
                   (merge-pathnames "buffer.txt" directory)
                   (%join-octets (%large-save-octets text newline) original))
                  :to-be nil)))))

  (it "saves over a changed large file after the overwrite answer"
    (cl-weave:expect-assertions 5)
    (host-kit:with-temporary-directory (directory)
      (let* ((path (merge-pathnames "big.txt" directory))
             (newline (string #\Newline))
             (text (format nil "edit~%"))
             (original (%large-save-file-contents newline)))
        (%write-test-file-octets path original)
        (multiple-value-bind (exit-code output)
            (%run-large-save-child directory :overwrite text)
          (expect exit-code :to-equal 0)
          (expect output :to-contain (%large-save-heap-line))
          (expect output :to-contain "prompt outcome=NONE")
          (expect output :to-contain "overwrite SAVED modified=NIL")
          (expect (%octet-mismatch
                   path
                   (%join-octets (%large-save-octets text newline) original))
                  :to-be nil)))))

  (it "keeps the edits and the old contents when a large save fails"
    (cl-weave:expect-assertions 5)
    (host-kit:with-temporary-directory (directory)
      (let* ((path (merge-pathnames "big.txt" directory))
             (newline (string #\Newline))
             (text (format nil "~A~%" (make-string 400000 :initial-element #\e)))
             (original (%large-save-file-contents newline)))
        (%write-test-file-octets path original)
        (multiple-value-bind (exit-code output)
            ;; The backup of the old contents fits below the limit; the new
            ;; contents do not.
            (%run-large-save-child directory :failed-write text
                                   :size-limit (+ (length original) 200000))
          (expect exit-code :to-equal 0)
          (expect output :to-contain (%large-save-heap-line))
          (expect output :to-contain "first FAILED modified=T")
          (expect (some (lambda (candidate)
                          (null (%octet-mismatch candidate original)))
                        (cons path
                              (uiop:directory-files
                               (merge-pathnames "backups/" directory))))
                  :to-be-truthy)
          (expect (%octet-mismatch
                   (merge-pathnames "buffer.txt" directory)
                   (%join-octets (%large-save-octets text newline) original))
                  :to-be nil))))))

(describe "encoding after a save"
  (it "saves a former Latin-1 file as UTF-8 once its last non-ASCII character is gone"
    (host-kit:with-temporary-directory (directory)
      (let ((path (merge-pathnames "note.txt" directory))
            (loom/feature/files::*loom-backup-directory*
              (merge-pathnames "backups/" directory)))
        (%write-test-file-octets path #(99 97 102 #xe9 10))
        (%with-minibuffer-state (minibuffer "")
          (let ((buffer (loom/feature/files:visit-file path)))
            (expect (loom/feature/files:file-format-indicator buffer)
                    :to-equal "LF Latin-1")
            (buffer-set-point buffer 0 3)
            (loom/core/buffer:buffer-delete-char buffer)
            (buffer-save buffer)
            (expect (%read-test-file-octets path) :to-equalp #(99 97 102 10))
            (expect (loom/feature/files:file-format-indicator buffer)
                    :to-equal "LF UTF-8")
            (buffer-insert-string buffer (string (code-char #x65e5)))
            (buffer-save buffer)
            (expect (%read-test-file-octets path)
                    :to-equalp #(99 97 102 #xe6 #x97 #xa5 10))))))))

(describe "memory exhaustion before a save writes"
  (it "reports an error, keeps the edits, and leaves the file alone"
    (host-kit:with-temporary-directory (directory)
      (let ((path (merge-pathnames "note.txt" directory))
            (original (symbol-function 'loom/feature/files::%backup-existing-file))
            (repaints 0))
        (host-kit:write-file-string "old" path)
        (%with-minibuffer-state (minibuffer "")
          (let ((buffer (loom/feature/files:visit-file path))
                (loom/feature/files:*screen-overwritten-function*
                  (lambda () (incf repaints)))
                (loom/feature/files::*loom-backup-directory*
                  (merge-pathnames "backups/" directory)))
            (buffer-insert-string buffer "new ")
            (unwind-protect
                 (progn
                   (setf (symbol-function 'loom/feature/files::%backup-existing-file)
                         (lambda (path)
                           (declare (ignore path))
                           (error 'storage-condition)))
                   (expect (handler-case (progn (buffer-save buffer) "saved")
                             (error (condition) (princ-to-string condition)))
                           :to-contain "Not enough memory to save"))
              (setf (symbol-function 'loom/feature/files::%backup-existing-file)
                    original))
            (expect repaints :to-equal 1)
            (expect (buffer-text buffer) :to-equal "new old")
            (expect (loom/core/buffer:buffer-modified-p buffer) :to-be-truthy)
            (expect (host-kit:read-file-string path) :to-equal "old")
            (buffer-save buffer)
            (expect (loom:minibuffer-message-string minibuffer) :to-contain "Wrote")
            (expect (host-kit:read-file-string path) :to-equal "new old")))))))

(describe "external changes during a save"
  (it "refuses the save when a before-save hook changes the file"
    (host-kit:with-temporary-directory (directory)
      (let ((path (merge-pathnames "note.txt" directory))
            (loom/core/editor-session::*session-hooks* (make-hash-table :test #'eq))
            (loom/feature/files::*loom-backup-directory*
              (merge-pathnames "backups/" directory)))
        (host-kit:write-file-string "old" path)
        (%with-minibuffer-state (minibuffer "")
          (declare (ignore minibuffer))
          (let ((buffer (loom/feature/files:visit-file path)))
            (buffer-insert-string buffer "new ")
            (loom/core/editor-session:register-session-hook
             :before-save :feature/files
             (lambda (session saved-buffer)
               (declare (ignore session saved-buffer))
               (%write-test-file-octets path #(98 108 100))))
            (signals loom/feature/files::%file-changed-on-disk (buffer-save buffer))
            (expect (loom/core/buffer:buffer-modified-p buffer) :to-be-truthy)
            (expect (host-kit:read-file-string path) :to-equal "bld"))))))

  (it "refuses the save when the file changes after its backup"
    (host-kit:with-temporary-directory (directory)
      (let ((path (merge-pathnames "note.txt" directory))
            (original (symbol-function 'loom/feature/files::%backup-existing-file))
            (loom/feature/files::*loom-backup-directory*
              (merge-pathnames "backups/" directory)))
        (host-kit:write-file-string "old" path)
        (%with-minibuffer-state (minibuffer "")
          (declare (ignore minibuffer))
          (let ((buffer (loom/feature/files:visit-file path)))
            (buffer-insert-string buffer "new ")
            (unwind-protect
                 (progn
                   (setf (symbol-function 'loom/feature/files::%backup-existing-file)
                         (lambda (path)
                           (prog1 (funcall original path)
                             (%write-test-file-octets path #(98 108 100)))))
                   (signals loom/feature/files::%file-changed-on-disk
                            (buffer-save buffer)))
              (setf (symbol-function 'loom/feature/files::%backup-existing-file)
                    original))
            (expect (loom/core/buffer:buffer-modified-p buffer) :to-be-truthy)
            (expect (host-kit:read-file-string path) :to-equal "bld")))))))
