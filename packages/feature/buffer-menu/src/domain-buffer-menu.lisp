(in-package #:loom/feature/buffer-menu)

(defun buffer-menu-special-name-p (name)
  "Return true when NAME uses the *NAME* convention of internal buffers."
  (and (> (length name) 1)
       (char= (char name 0) #\*)
       (char= (char name (1- (length name))) #\*)))

(defun buffer-menu-abbreviate-path (path home)
  "Return PATH with a leading HOME directory replaced by ~, or \"\" for NIL."
  (cond
    ((null path) "")
    ((or (null home) (zerop (length home))) path)
    (t
     (let ((prefix (if (char= (char home (1- (length home))) #\/)
                       home
                       (concatenate 'string home "/"))))
       (cond
         ((string= path (subseq prefix 0 (1- (length prefix)))) "~")
         ((and (> (length path) (length prefix))
               (string= prefix path :end2 (length prefix)))
          (concatenate 'string "~/" (subseq path (length prefix))))
         (t path))))))

(defun buffer-menu-mark-char (mark)
  "Return the character for MARK: :DELETE, :SAVE, or NIL."
  (ecase mark
    (:delete #\D)
    (:save #\S)
    ((nil) #\Space)))

(progn
  (defun %buffer-menu-icon (path)
    (let ((extension (and (plusp (length path)) (pathname-type (pathname path)))))
      (code-char
       (cond ((and (plusp (length path))
                   (char= (char path (1- (length path))) #\/)) #xE5FF)
             ((and extension (member extension (quote ("lisp" "asd" "el"))
                                     :test (function string-equal))) #xE6B0)
             ((and extension (string-equal extension "nix")) #xF313)
             ((and extension (string-equal extension "md")) #xE73E)
             ((and extension (string-equal extension "org")) #xE633)
             (t #xF15B)))))
  (defun %buffer-menu-pad (text width)
    (format nil "~vA" width text)))

(defun buffer-menu-format-lines (rows)
  "Return ROWS as newline-separated lines, one per row and no header.

Each row is a list (MARK CURRENT-P READ-ONLY-P MODIFIED-P NAME SIZE MODE PATH).
The icon precedes the mark and status flags, followed by the name, the
right-aligned size, the mode, and PATH. Column widths come from the widest
value in ROWS; trailing spaces are dropped."
  (let ((name-width 0)
        (size-width 0)
        (mode-width 0))
    (dolist (row rows)
      (destructuring-bind (mark current-p read-only-p modified-p name size mode path)
          row
        (declare (ignore mark current-p read-only-p modified-p path))
        (setf name-width (max name-width (length name))
              size-width (max size-width (length (princ-to-string size)))
              mode-width (max mode-width (length mode)))))
    (format nil "~{~A~^~%~}"
            (mapcar
             (lambda (row)
               (destructuring-bind (mark current-p read-only-p modified-p name size mode path)
                   row
                 (string-right-trim
                  " "
                  (format nil "~C ~C ~C~C~C ~A ~vD ~A ~A" (%buffer-menu-icon path) (buffer-menu-mark-char mark) (if current-p #\. #\Space) (if read-only-p #\% #\Space) (if modified-p #\* #\Space) (%buffer-menu-pad name name-width) size-width size (%buffer-menu-pad mode mode-width) path))))
             rows))))
