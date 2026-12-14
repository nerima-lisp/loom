(in-package #:loom/test)

(defun %face-test-source-files (directory)
  (append (remove-if-not (lambda (path) (equal (pathname-type path) "lisp"))
                         (uiop:directory-files directory))
          (loop for child in (uiop:subdirectories directory)
                unless (member "t" (pathname-directory child) :test (function equal))
                  append (%face-test-source-files child))))

(defun %face-test-numeric-style-p (text)
  (some (lambda (prefix)
          (loop for start = (search prefix text) then (search prefix text :start2 (1+ start))
                while start
                thereis (let ((index (+ start (length prefix))))
                          (and (< index (length text)) (digit-char-p (char text index))))))
        (list "(:fg " "(:bg ")))

(describe "face styles and terminal reports"
  (it "keeps numeric colors out of drawing source outside the face table"
    (let* ((root (asdf:system-source-directory "loom"))
           (files (append (%face-test-source-files (merge-pathnames "src/" root))
                          (%face-test-source-files (merge-pathnames "packages/" root))))
           (sources (remove-if-not (lambda (path) (search "/src/" (namestring path))) files))
           (table (merge-pathnames "packages/feature/face/src/domain-face.lisp" root)))
      (expect (> (length sources) 0) :to-be t)
      (dolist (file sources)
        (unless (equal file table)
          (expect (%face-test-numeric-style-p (uiop:read-file-string file)) :to-be nil)))))

  (cl-weave:it-property
      "discards terminal responses across every generated split without leaking control bytes"
      ((value (cl-weave:gen-integer :min 0 :max 65535)))
    (let* ((report (sb-ext:string-to-octets
                    (format nil "~C]11;rgb:~X/0000/ffff~C\\" #\Esc value #\Esc)
                    :external-format :utf-8))
           (input
             (concatenate (quote (vector (unsigned-byte 8)))
                          #(97) report
                          #(27 93 49 49 59 63 7)
                          #(27 95 107 105 116 116 121 27 92)
                          #(27 80 49 59 50 113 27 92)
                          #(27 91 63 49 59 50 99)
                          #(122))))
      (loop for split from 0 to (length input)
            do (let* ((loom::*terminal-report-parser* (loom::%make-terminal-report-parser))
                      (first (loom::%filter-terminal-reports (subseq input 0 split)))
                      (second (loom::%filter-terminal-reports (subseq input split)))
                      (result (concatenate (quote (vector (unsigned-byte 8))) first second)))
                 (expect result :to-equalp #(97 122)))))))
