(in-package #:loom/core/command)
(progn
  (register-command-spec :feature/shell "pipe-command" "pipe-command" #'loom/feature/shell:pipe-command
    :keys '((:alt #\!))
    :keymap :global :group "tooling" :help "M-! Pipe command" :help-order 4
    :mutates nil :prompts '(:free-string) :needs-region nil :external '("shell") :modes '(:all))
  (register-command-spec :feature/shell "shell-command-on-region" "shell-command-on-region" #'loom/feature/shell:shell-command-on-region
    :keys '((:alt #\|)) :keymap :global :group "tooling"
    :help "M-| Shell command on region" :help-order 58
    :mutates t :prompts '(:free-string) :needs-region t :external '("shell") :modes '(:all)))
