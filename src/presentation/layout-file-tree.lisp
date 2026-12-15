(in-package #:loom)

(defun %layout-path-label (path)
  "Return PATH's last path component (file or directory name) for display in
the file-tree sidebar, e.g. a pathname printing as \"/root/sub/\" becomes
\"sub\" and \"/root/a.txt\" becomes \"a.txt\". Works for both real pathnames
(as LOOM-FS-LIST-DIRECTORY returns), named as the operating system names
them, and the plain slash-delimited path strings the test child-lister uses."
  (if (pathnamep path)
      (native-path-basename path)
      (let* ((full (if (stringp path) path (namestring path)))
             (trimmed (string-right-trim "/" full))
             (slash (position #\/ trimmed :from-end t)))
        (if slash (subseq trimmed (1+ slash)) trimmed))))

(progn
  (defun %layout-icon-kind (kind)
    (code-char (case kind
                 (:directory #xE5FF) (:lisp #xE6B0) (:nix #xF313)
                 (:markdown #xE73E) (:org #xE633) (otherwise #xF15B))))
  (defun %layout-icon-path (path directory-p)
    (if directory-p
        :directory
        (let ((extension (pathname-type (pathname path))))
          (cond ((and extension (member extension (quote ("lisp" "asd" "el"))
                                        :test (function string-equal))) :lisp)
                ((and extension (string-equal extension "nix")) :nix)
                ((and extension (string-equal extension "md")) :markdown)
                ((and extension (string-equal extension "org")) :org)
                (t :other)))))
  (defun %layout-file-tree-row (path depth selected width &optional directory-p)
    (let* ((indent (make-string (* 2 depth) :initial-element #\Space))
           (text (format nil "~C ~A~A" (%layout-icon-kind (%layout-icon-path path directory-p))
                         indent (%layout-path-label path))))
      (values (%layout-truncate-to-width text width)
              (when (equal path selected) (quote (:face :file-tree-selected)))))))

(defun %layout-draw-file-tree (renderer file-tree width height)
  "Draw the single entry prefix returned by viewport preparation."
  (let ((entries (loom/feature/file-tree:file-tree-prepare-viewport
                  file-tree width height)))
    (when (plusp width)
      (let ((top (loom/feature/file-tree:file-tree-scroll-top file-tree))
            (selected (loom/feature/file-tree:file-tree-selected-path file-tree)))
        (loop for (path depth kind) in (nthcdr top entries)
              for row from 0 below height
              do (multiple-value-bind (visible style)
                     (%layout-file-tree-row path depth selected width (eq :directory kind))
                   (loom-renderer-write-string renderer 0 row visible :style style)))))))
