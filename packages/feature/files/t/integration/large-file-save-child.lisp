(in-package #:loom/feature/files)

(sb-alien:define-alien-routine ("getrlimit" %child-getrlimit) sb-alien:int
  (resource sb-alien:int)
  (limits (* t)))

(sb-alien:define-alien-routine ("setrlimit" %child-setrlimit) sb-alien:int
  (resource sb-alien:int)
  (limits (* t)))

(defun %call-with-file-size-limit (octets function)
  "Call FUNCTION while writes past OCTETS in any file fail with EFBIG."
  (let ((file-size-resource 1))
    (sb-sys:enable-interrupt sb-posix:sigxfsz :ignore)
    (sb-alien:with-alien ((limits (array (sb-alien:unsigned 64) 2)))
      (flet ((check (result)
               (unless (zerop result)
                 (error "Changing the file size limit failed.")))
             (address ()
               (sb-alien:cast (sb-alien:addr limits) (* t))))
        (check (%child-getrlimit file-size-resource (address)))
        (let ((original (sb-alien:deref limits 0)))
          (setf (sb-alien:deref limits 0) octets)
          (check (%child-setrlimit file-size-resource (address)))
          (unwind-protect (funcall function)
            (setf (sb-alien:deref limits 0) original)
            (check (%child-setrlimit file-size-resource (address)))))))))

(defun %child-insert (buffer line text)
  (buffer-set-point buffer line 0)
  (buffer-insert-string buffer text))

(defun %child-save-outcome (buffer)
  (handler-case (progn (buffer-save buffer) :saved)
    (%file-changed-on-disk () :changed-on-disk)
    (error (condition)
      (format *error-output* "~&~A~%" condition)
      :failed)))

(defun %child-report (label buffer)
  (format t "~&~A ~A modified=~A~%"
          label (%child-save-outcome buffer) (and (buffer-modified-p buffer) t))
  (finish-output))

(defun %child-overwrite (session buffer)
  "Save BUFFER over an external change by answering o at the prompt."
  (register-recent-file-recorder :loom (lambda (path) (declare (ignore path))))
  (let* ((minibuffer (loom/core/minibuffer:make-minibuffer))
         (*editor-state*
           (loom/core/editor-session:make-editor-state
            :session session :minibuffer minibuffer))
         (outcome :none))
    (confirm-save-buffer buffer
                         :on-saved (lambda () (setf outcome :saved))
                         :on-skipped (lambda () (setf outcome :skipped))
                         :on-cancelled (lambda () (setf outcome :cancelled)))
    (format t "~&prompt outcome=~A~%" outcome)
    (let ((confirm (loom/core/minibuffer::%minibuffer-on-confirm minibuffer)))
      (loom/core/minibuffer:minibuffer-deactivate minibuffer)
      (funcall confirm "o"))
    (format t "~&overwrite ~A modified=~A~%"
            outcome (and (buffer-modified-p buffer) t))
    (finish-output)))

(defun %child-write-buffer-text (buffer path)
  (with-open-file (stream path :direction :output :external-format :utf-8)
    (write-string (buffer-text buffer) stream)))

(defun %child-change-last-line (path)
  "Change one octet in PATH without changing its size or modification time."
  (let ((modified (sb-posix:stat-mtime (sb-posix:stat path))))
    (with-open-file (stream path :direction :io :if-exists :overwrite
                                 :element-type '(unsigned-byte 8))
      (file-position stream (- (file-length stream) 2))
      (write-byte (char-code #\!) stream))
    (sb-posix:utime path modified modified)))

(defun %run-large-file-save-child (scenario directory second-text size-limit)
  (flet ((path (name)
           (namestring (merge-pathnames name directory))))
    (let* ((*loom-backup-directory* (merge-pathnames "backups/" directory))
           (*editor-session*
             (loom/core/editor-session:make-editor-session
              '(:core/window-tree :feature/workspace :feature/keyboard-macro
                :feature/buffers)
              :initial-slices '((:core/window-tree)
                                (:feature/workspace)
                                (:feature/keyboard-macro))))
           (path (path "big.txt"))
           (buffer (buffer-load path)))
      (register-buffer *editor-session* buffer)
      (format t "~&heap=~D~%" (sb-ext:dynamic-space-size))
      (%child-insert buffer 0 (host-kit:read-file-string (path "first-edit.txt")))
      (ecase scenario
        (:save-twice
         (%child-report "first" buffer)
         (host-kit:copy-file path (path "first-save.txt"))
         (%child-insert buffer
                        (1- (loom/core/buffer:buffer-line-count buffer))
                        second-text)
         (%child-report "second" buffer))
        (:external-change
         (%child-change-last-line path)
         (%child-report "first" buffer)
         (%child-write-buffer-text buffer (path "buffer.txt")))
        (:overwrite
         (%child-change-last-line path)
         (%child-overwrite *editor-session* buffer))
        (:failed-write
         (%call-with-file-size-limit
          size-limit (lambda () (%child-report "first" buffer)))
         (%child-write-buffer-text buffer (path "buffer.txt")))))))
