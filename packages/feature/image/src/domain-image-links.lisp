(in-package #:loom/feature/image)

(defparameter +image-extensions+
  '("png" "jpg" "jpeg" "gif" "webp" "bmp" "svg" "tif" "tiff" "avif" "ico")
  "File name extensions an Org file link needs to count as an image link.")

(defun %url-scheme-p (target)
  (let ((colon (position #\: target)))
    (and colon (plusp colon) (alpha-char-p (char target 0))
         (every (lambda (character)
                  (or (alphanumericp character) (find character "+.-")))
                (subseq target 0 colon)))))

(defun %relative-target-p (target)
  (and (plusp (length target))
       (not (find (char target 0) "/~"))
       (not (%url-scheme-p target))))

(defun %markdown-destination (text start)
  "Return the link destination of the Markdown link whose `](' ends before
START in TEXT, without a title or angle brackets, or NIL."
  (let ((end (position #\) text :start start)))
    (when end
      (let* ((raw (string-trim " 	" (subseq text start end)))
             (raw (if (and (plusp (length raw)) (char= (char raw 0) #\<))
                      (subseq raw 1 (position #\> raw))
                      (subseq raw 0 (position-if (lambda (c) (find c " 	")) raw)))))
        raw))))

(defun %markdown-image-path (text)
  (loop for opening = (search "![" text) then (search "![" text :start2 (+ opening 2))
        while opening
        do (let ((closing (search "](" text :start2 (+ opening 2))))
             (when closing
               (let ((target (%markdown-destination text (+ closing 2))))
                 (when (and target (%relative-target-p target))
                   (return target)))))))

(defun %image-extension-p (target)
  (let ((dot (position #\. target :from-end t)))
    (and dot (member (subseq target (1+ dot)) +image-extensions+
                     :test #'string-equal))))

(defun %org-image-path (text)
  (loop for opening = (search "[[file:" text) then (search "[[file:" text :start2 (+ opening 7))
        while opening
        do (let* ((start (+ opening 7))
                  (end (position #\] text :start start)))
             (when end
               (let* ((target (subseq text start end))
                      (target (subseq target 0 (search "::" target))))
                 (when (and (%relative-target-p target) (%image-extension-p target))
                   (return target)))))))

(defun line-image-path (text mode)
  "Return the relative file name of the first image link in the line TEXT of a
buffer in major MODE, or NIL. A Markdown image link is `![alt](target)'; an Org
link is `[[file:target]]' whose target has an image extension. Targets with a
URL scheme and absolute targets are not image links."
  (case mode
    (:markdown (%markdown-image-path text))
    (:org (%org-image-path text))))
