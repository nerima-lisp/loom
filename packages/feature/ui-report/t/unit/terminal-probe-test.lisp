(in-package #:loom/test)

(defun %probe-test-octets (&rest parts)
  (apply (function concatenate) (quote (vector (unsigned-byte 8)))
         (mapcar (lambda (part)
                   (if (stringp part)
                       (sb-ext:string-to-octets part :external-format :utf-8)
                       part))
                 parts)))

(defun %probe-test-filter-split (input split &optional (pending t))
  "Filter INPUT as two reads cut at SPLIT through one fresh parser."
  (let ((loom::*terminal-report-parser* (loom::%make-terminal-report-parser)))
    (setf (loom::%terminal-report-parser-cpr-pending loom::*terminal-report-parser*) pending)
    (concatenate (quote (vector (unsigned-byte 8)))
                 (loom::%filter-terminal-reports (subseq input 0 split))
                 (loom::%filter-terminal-reports (subseq input split)))))

(defparameter *probe-test-escape* (string (code-char 27)))

(defun %probe-test-esc (&rest parts)
  (format nil "~A~{~A~}" *probe-test-escape* parts))

(describe "terminal probe replies"
  (cl-weave:it-property
      "discards every reply of the probe across every split and keeps the keys around them"
      ((value (cl-weave:gen-integer :min 0 :max 65535)))
    (let ((input (%probe-test-octets
                  "a"
                  (%probe-test-esc (format nil "]11;rgb:~(~X~)/0000/ffff" value) *probe-test-escape* "\\")
                  (%probe-test-esc "[1;" (format nil "~D" (1+ (mod value 3))) "R")
                  (%probe-test-esc "_Gi=31;OK" *probe-test-escape* "\\")
                  (%probe-test-esc "[?2026;2$y")
                  (%probe-test-esc "P1$r0m" *probe-test-escape* "\\")
                  (%probe-test-esc "[?62;4c")
                  "z")))
      (loop for split from 0 to (length input)
            do (expect (%probe-test-filter-split input split) :to-equalp #(97 122)))))

  (it "discards a mode report even when no cursor position request is pending"
    (let ((input (%probe-test-octets "x" (%probe-test-esc "[?2026;0$y") "y")))
      (expect (%probe-test-filter-split input 4 nil) :to-equalp #(120 121))))

  (it "keeps a cursor position report as a key when no request is pending"
    (let ((input (%probe-test-octets (%probe-test-esc "[1;2R"))))
      (expect (%probe-test-filter-split input 3 nil) :to-equalp input)))

  (it "discards only the first cursor position report"
    (let* ((report (%probe-test-octets (%probe-test-esc "[1;2R")))
           (input (concatenate (quote (vector (unsigned-byte 8))) report #(107) report)))
      (loop for split from 0 to (length input)
            do (expect (%probe-test-filter-split input split)
                       :to-equalp (concatenate (quote (vector (unsigned-byte 8))) #(107) report)))))

  (it "hands the second cursor position report to the decoder as a key"
    (let* ((report (%probe-test-octets (%probe-test-esc "[1;2R")))
           (loom::*terminal-report-parser* (loom::%make-terminal-report-parser))
           (decoder (cl-tty-kit:make-input-decoder :collect-bracketed-paste t)))
      (setf (loom::%terminal-report-parser-cpr-pending loom::*terminal-report-parser*) t)
      (expect (length (cl-tty-kit:decode-input-chunk
                       decoder (loom::%filter-terminal-reports report)))
              :to-be 0)
      (let ((events (cl-tty-kit:decode-input-chunk
                     decoder (loom::%filter-terminal-reports report))))
        (expect (length events) :to-be 1)
        (expect (typep (first events) (quote cl-tty-kit:key-event)) :to-be t))))

  (it "keeps other CSI keys while a cursor position report is pending"
    (let ((input (%probe-test-octets (%probe-test-esc "[1;5C") (%probe-test-esc "[15~") (%probe-test-esc "[R"))))
      (expect (%probe-test-filter-split input 6) :to-equalp input)))

  (it "records what the replies say"
    (let ((capabilities (loom/feature/ui-report:make-terminal-capabilities)))
      (flet ((record (text)
               (loom::%record-probe-report
                capabilities (map (quote vector) (function char-code) text))))
        (record (%probe-test-esc "[1;2R"))
        (record (%probe-test-esc "_Gi=31;OK" *probe-test-escape* "\\"))
        (record (%probe-test-esc "_Gi=77;OK" *probe-test-escape* "\\"))
        (record (%probe-test-esc "[?2026;2$y"))
        (record (%probe-test-esc "[?1;1$y"))
        (record (%probe-test-esc "]11;rgb:ffff/ffff/ffff" *probe-test-escape* "\\"))
        (record (%probe-test-esc "[?62;4c")))
      (expect (loom/feature/ui-report:capabilities-ambiguous-width capabilities) :to-be 1)
      (expect (loom/feature/ui-report:capabilities-kitty-reply capabilities) :to-equal (cons :ok "OK"))
      (expect (loom/feature/ui-report:capabilities-sync-state capabilities) :to-be :reset)
      (expect (loom/feature/ui-report:capabilities-background capabilities) :to-equal (list 255 255 255))
      (expect (loom/feature/ui-report:capabilities-da1-parameters capabilities) :to-equal (list 62 4))
      (expect (loom/feature/ui-report:capabilities-da1-replied-p capabilities) :to-be t))))
