(in-package #:loom/core/command)

(register-command-spec
 :feature/ui-report "loom-ui-report" "loom-ui-report" #'loom/feature/ui-report:loom-ui-report
 :keys '()
 :keymap :global
 :group "help"
 :help "M-x loom-ui-report Show terminal capabilities"
 :help-order 62
 :mutates nil
 :prompts '()
 :needs-region nil
 :external '()
 :modes '(:all))
