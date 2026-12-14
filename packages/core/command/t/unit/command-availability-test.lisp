(in-package #:loom/test)

(defun %availability-spec (id &key mutates needs-region (modes '(:all)))
  (loom/core/command:register-command-spec
   :test id id (function identity)
   :mutates mutates :prompts nil :needs-region needs-region
   :external nil :modes modes))

(describe "command availability facts"
  (it "stores the gates the rulebase derives when a command is registered"
    (let ((loom/core/command::*registered-command-specs* nil))
      (expect (loom/core/command::%command-spec-availability
               (%availability-spec "test/plain"))
              :to-equal nil)
      (expect (loom/core/command::%command-spec-availability
               (%availability-spec "test/edit" :mutates t))
              :to-equal '(:read-only))
      (expect (loom/core/command::%command-spec-availability
               (%availability-spec "test/region" :needs-region t))
              :to-equal '(:no-region))
      (expect (loom/core/command::%command-spec-availability
               (%availability-spec "test/local" :modes '(:buffer-menu)))
              :to-equal '(:wrong-mode))
      (expect (loom/core/command::%command-spec-availability
               (%availability-spec "load-session" :mutates t))
              :to-equal nil)))

  (it "answers from the stored gates without querying the rulebase"
    (let* ((loom/core/command::*registered-command-specs* nil)
           (edit (%availability-spec "test/edit" :mutates t))
           (region (%availability-spec "test/region" :needs-region t))
           (local (%availability-spec "test/local" :modes '(:buffer-menu)))
           (buffer (loom/core/buffer:make-buffer :initial-content "abc"))
           (loom/core/command::*command-fact-rulebase* nil))
      (expect (loom/core/command:command-spec-unavailable-reason edit buffer) :to-be nil)
      (loom/core/buffer:buffer-set-read-only buffer t)
      (expect (loom/core/command:command-spec-unavailable-reason edit buffer)
              :to-equal "read-only")
      (expect (loom/core/command:command-spec-unavailable-reason region buffer)
              :to-equal "no region")
      (loom/core/buffer:buffer-set-mark buffer 0 1)
      (expect (loom/core/command:command-spec-unavailable-reason region buffer) :to-be nil)
      (expect (loom/core/command:command-spec-unavailable-reason local buffer)
              :to-equal "wrong mode")
      (loom/core/buffer:buffer-set-major-mode buffer :buffer-menu)
      (expect (loom/core/command:command-spec-unavailable-reason local buffer) :to-be nil)))

  (it "puts the reason before the key and help text in the annotation"
    (let* ((loom/core/command::*registered-command-specs* nil)
           (spec (loom/core/command:register-command-spec
                  :test "test/cut" "test-cut" (function identity)
                  :keys (list (list (list :control #\k)))
                  :help "C-k Cut" :help-order 1
                  :mutates t :prompts nil :needs-region nil
                  :external nil :modes '(:all)))
           (buffer (loom/core/buffer:make-buffer :initial-content "abc")))
      (expect (loom/core/command:command-spec-annotation spec buffer) :to-equal "C-k Cut")
      (loom/core/buffer:buffer-set-read-only buffer t)
      (expect (loom/core/command:command-spec-annotation spec buffer)
              :to-equal "read-only  C-k Cut")
      (expect (loom/core/command:command-spec-annotation spec) :to-equal "C-k Cut")))

  (it "reads confirmation tiers from the rulebase facts"
    (multiple-value-bind (tier control keys) (loom/core/command:confirmation-fact :save)
      (expect tier :to-equal 2)
      (expect control :to-equal "Save ~A? [s]ave [d]iscard [c]ancel ")
      (expect keys :to-equal "sdc"))
    (expect (nth-value 0 (loom/core/command:confirmation-fact :parent)) :to-equal 1)
    (expect (nth-value 0 (loom/core/command:confirmation-fact :git-discard)) :to-equal 3)
    (expect (let ((loom/core/command::*command-fact-rulebase* nil))
              (nth-value 2 (loom/core/command:confirmation-fact :recover)))
            :to-equal "rdi")
    (expect (handler-case (loom/core/command:confirmation-fact :missing)
              (error () :unknown))
            :to-equal :unknown)))
