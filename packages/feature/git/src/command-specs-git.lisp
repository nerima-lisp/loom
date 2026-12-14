(in-package #:loom/core/command)
(register-command-spec :feature/git "git-status" "git-status" #'loom/feature/git:git-status
  :keys '((( :control #\x) #\g))
  :keymap :global :group "tooling" :help "C-x g Git status" :help-order 5
  :mutates nil :prompts '() :needs-region nil :external '("git") :modes '(:all))
(register-command-spec :feature/git "git-diff" "git-diff" #'loom/feature/git:git-diff
  :keys '() :keymap :global :group "tooling" :help "M-x git-diff" :help-order 6
  :mutates nil :prompts '() :needs-region nil :external '("git") :modes '(:all))
(register-command-spec :feature/git "git-diff-staged" "git-diff-staged" #'loom/feature/git:git-diff-staged
  :keys '() :keymap :global :group "tooling" :help "M-x git-diff-staged" :help-order 7
  :mutates nil :prompts '() :needs-region nil :external '("git") :modes '(:all))
(register-command-spec :feature/git "git-stage-file" "git-stage-file" #'loom/feature/git:git-stage-file
  :keys '() :keymap :global :group "tooling" :help "M-x git-stage-file" :help-order 8
  :mutates nil :prompts '(:free-string) :needs-region nil :external '("git") :modes '(:all))
(register-command-spec :feature/git "git-unstage-file" "git-unstage-file" #'loom/feature/git:git-unstage-file
  :keys '() :keymap :global :group "tooling" :help "M-x git-unstage-file" :help-order 9
  :mutates nil :prompts '(:free-string) :needs-region nil :external '("git") :modes '(:all))
(progn
  (register-command-spec :feature/git "git-status-stage" nil (function loom/feature/git:git-status-stage)
    :keys (quote ((#\s))) :keymap :git-status-local :group "git status" :help nil :help-order nil
    :mutates nil :prompts (quote ()) :needs-region nil :external (quote ("git")) :modes (quote (:git-status)))
  (register-command-spec :feature/git "git-status-unstage" nil (function loom/feature/git:git-status-unstage)
    :keys (quote ((#\u))) :keymap :git-status-local :group "git status" :help nil :help-order nil
    :mutates nil :prompts (quote ()) :needs-region nil :external (quote ("git")) :modes (quote (:git-status)))
  (register-command-spec :feature/git "git-status-diff" nil (function loom/feature/git:git-status-diff)
    :keys (quote ((#\=))) :keymap :git-status-local :group "git status" :help nil :help-order nil
    :mutates nil :prompts (quote ()) :needs-region nil :external (quote ("git")) :modes (quote (:git-status)))
  (register-command-spec :feature/git "git-status-open" nil (function loom/feature/git:git-status-open)
    :keys (quote ((:enter))) :keymap :git-status-local :group "git status" :help nil :help-order nil
    :mutates nil :prompts (quote ()) :needs-region nil :external (quote ()) :modes (quote (:git-status)))
  (register-command-spec :feature/git "git-status-discard" nil (function loom/feature/git:git-status-discard)
    :keys (quote ((#\k))) :keymap :git-status-local :group "git status" :help nil :help-order nil
    :mutates nil :prompts (quote (:free-string)) :needs-region nil :external (quote ("git")) :modes (quote (:git-status)))
  (register-command-spec :feature/git "git-status-refresh" nil (function loom/feature/git:git-status-refresh)
    :keys (quote ((#\g))) :keymap :git-status-local :group "git status" :help nil :help-order nil
    :mutates nil :prompts (quote ()) :needs-region nil :external (quote ("git")) :modes (quote (:git-status)))
  (register-command-spec :feature/git "git-status-quit" nil (function loom/feature/git:git-status-quit)
    :keys (quote ((#\q))) :keymap :git-status-local :group "git status" :help nil :help-order nil
    :mutates nil :prompts (quote ()) :needs-region nil :external (quote ()) :modes (quote (:git-status)))
  (loom/feature/mode:register-major-mode
   :git-status :name "Git Status"
   :keybindings (list (cons #\s (function loom/feature/git:git-status-stage))
                      (cons #\u (function loom/feature/git:git-status-unstage))
                      (cons #\= (function loom/feature/git:git-status-diff))
                      (cons :enter (function loom/feature/git:git-status-open))
                      (cons #\k (function loom/feature/git:git-status-discard))
                      (cons #\g (function loom/feature/git:git-status-refresh))
                      (cons #\q (function loom/feature/git:git-status-quit)))))
