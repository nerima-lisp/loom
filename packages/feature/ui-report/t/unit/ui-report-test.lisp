(in-package #:loom/test)

(defun %ui-report-capabilities (&rest options)
  (apply (function loom/feature/ui-report:make-terminal-capabilities) options))

(defun %ui-report-lines (capabilities)
  (let ((text (loom/feature/ui-report:terminal-capabilities-report capabilities)))
    (loop for start = 0 then (1+ end)
          for end = (position #\Newline text :start start)
          while end collect (subseq text start end))))

(describe "terminal capability report"
  (it "reports every layer and the reason for a silent terminal"
    (let ((lines (%ui-report-lines (%ui-report-capabilities :color-depth :256 :term "xterm-256color"))))
      (expect (first lines) :to-equal "Loom UI report")
      (expect (member "L0 ASCII: enabled (always available)" lines :test (function string=)) :to-be-truthy)
      (expect (member "L1 Unicode lines: disabled (no cursor position report within 100ms)" lines
                      :test (function string=))
              :to-be-truthy)
      (expect (member "L3 Images: disabled (kitty: no reply; sixel: no DA1 reply)" lines :test (function string=))
              :to-be-truthy)
      (expect (member "Synchronized output: unsupported (no DECRQM 2026 reply within 100ms)" lines
                      :test (function string=))
              :to-be-truthy)
      (expect (member "Color depth: 256 colors (TERM=xterm-256color contains 256color)" lines
                      :test (function string=))
              :to-be-truthy)))

  (it "enables layers only for the replies that support them"
    (let ((narrow (%ui-report-capabilities :ambiguous-width 1))
          (wide (%ui-report-capabilities :ambiguous-width 2))
          (kitty (%ui-report-capabilities :kitty-id 31 :kitty-reply (cons :ok "OK")))
          (kitty-error (%ui-report-capabilities :kitty-id 31 :kitty-reply (cons :error "ENOTSUPPORTED")))
          (sixel (%ui-report-capabilities :da1-replied-p t :da1-parameters (list 62 4)))
          (no-sixel (%ui-report-capabilities :da1-replied-p t :da1-parameters (list 1 2))))
      (expect (loom/feature/ui-report:l1-enabled-p narrow) :to-be t)
      (expect (loom/feature/ui-report:l1-enabled-p wide) :to-be nil)
      (expect (loom/feature/ui-report:l1-enabled-p (%ui-report-capabilities)) :to-be nil)
      (expect (loom/feature/ui-report:l3-enabled-p kitty) :to-be t)
      (expect (loom/feature/ui-report:l3-enabled-p kitty-error) :to-be nil)
      (expect (loom/feature/ui-report:l3-enabled-p sixel) :to-be t)
      (expect (loom/feature/ui-report:l3-enabled-p no-sixel) :to-be nil)))

  (it "treats only set, reset, and permanently set as synchronized output support"
    (loop for (state expected) in '((:set t) (:reset t) (:permanently-set t)
                                    (:permanently-reset nil) (:not-recognized nil) (nil nil))
          do (expect (loom/feature/ui-report:synchronized-output-p
                      (%ui-report-capabilities :sync-state state))
                     :to-be expected)))

  (it "names the measured width and the report column"
    (expect (member "L1 Unicode lines: disabled (ambiguous-width character measured 2 columns; CPR column 3)"
                    (%ui-report-lines (%ui-report-capabilities :ambiguous-width 2))
                    :test (function string=))
            :to-be-truthy))

  (it "says when no probe ran"
    (expect (loom/feature/ui-report:terminal-capabilities-report nil)
            :to-equal (format nil "Loom UI report~%No terminal probe ran in this session.~%"))))
