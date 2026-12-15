(in-package #:loom/feature/image)

(defconstant +max-images-per-buffer+ 32
  "Most distinct image files decoded when a buffer is opened or saved.")

(defvar *image-reader* nil
  "Function from an operating-system path to a PNG-IMAGE, or NIL and a reason.
The file reader installs it when it loads.")

(defvar *buffer-images* (make-hash-table :test 'eq :weakness :key)
  "Maps a buffer to a table from each image link target of its last scan to
the decoded PNG-IMAGE, or NIL when the file was not an accepted PNG.")

(defun %buffer-directory-name (buffer)
  (let* ((path (loom/core/editor-session:native-path-namestring
                (loom/core/buffer:buffer-path buffer)))
         (slash (position #\/ path :from-end t)))
    (if slash (subseq path 0 (1+ slash)) "")))

(defun %text-lines (text)
  (loop for start = 0 then (1+ end)
        for end = (position #\Newline text :start start)
        collect (subseq text start end)
        while end))

(defun load-buffer-images (buffer)
  "Decode the PNG file each image link of BUFFER names and remember the results
for BUFFER, replacing the earlier ones. This reads files: call it only when
BUFFER is opened or saved."
  (let ((table (make-hash-table :test #'equal))
        (mode (loom/core/buffer:buffer-major-mode buffer)))
    (when (and (loom/core/buffer:buffer-path buffer) (member mode '(:markdown :org)))
      (let ((directory (%buffer-directory-name buffer)))
        (dolist (line (%text-lines (loom/core/buffer:buffer-text buffer)))
          (let ((target (line-image-path line mode)))
            (when (and target
                       (not (nth-value 1 (gethash target table)))
                       (< (hash-table-count table) +max-images-per-buffer+))
              (setf (gethash target table)
                    (values (funcall *image-reader* (concatenate 'string directory target)))))))))
    (setf (gethash buffer *buffer-images*) table)))

(defun buffer-line-image (buffer text)
  "Return the file name of the image link in the line TEXT of BUFFER, and the
PNG-IMAGE decoded for it when BUFFER's last open or save found one. Both are
NIL for a line without an image link. This does no I/O."
  (let ((target (and (loom/core/buffer:buffer-path buffer)
                     (line-image-path text (loom/core/buffer:buffer-major-mode buffer)))))
    (when target
      (let ((table (gethash buffer *buffer-images*)))
        (values target (and table (gethash target table)))))))

(defun %refresh-buffer-images (session buffer)
  (declare (ignore session))
  (load-buffer-images buffer)
  nil)

(defun %forget-buffer-images (session buffer reason)
  (declare (ignore session reason))
  (remhash buffer *buffer-images*)
  nil)

(eval-when (:load-toplevel :execute)
  (loom/core/editor-session:register-session-hook
   :after-file-open :feature/image #'%refresh-buffer-images)
  (loom/core/editor-session:register-session-hook
   :after-save :feature/image #'%refresh-buffer-images)
  (loom/core/editor-session:register-session-hook
   :buffer-close :feature/image #'%forget-buffer-images))
