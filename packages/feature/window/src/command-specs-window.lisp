(in-package #:loom/core/command)
(register-command-spec :feature/window "split-window-below" "split-window-below" #'loom/feature/window:split-window-below
  :keys '(((:control #\x) #\2)) :keymap :global :group "windows and workspaces" :help nil :help-order nil
  :mutates nil :prompts '() :needs-region nil :external '() :modes '(:all))
(register-command-spec :feature/window "split-window-right" "split-window-right" #'loom/feature/window:split-window-right
  :keys '(((:control #\x) #\3)) :keymap :global :group "windows and workspaces" :help nil :help-order nil
  :mutates nil :prompts '() :needs-region nil :external '() :modes '(:all))
(register-command-spec :feature/window "other-window" "other-window" #'loom/feature/window:other-window
  :keys '(((:control #\x) #\o)) :keymap :global :group "windows and workspaces" :help nil :help-order nil
  :mutates nil :prompts '() :needs-region nil :external '() :modes '(:all))
(register-command-spec :feature/window "delete-window" "delete-window" #'loom/feature/window:delete-window
  :keys '(((:control #\x) #\0)) :keymap :global :group "windows and workspaces" :help nil :help-order nil
  :mutates nil :prompts '() :needs-region nil :external '() :modes '(:all))
(register-command-spec :feature/window "delete-other-windows" "delete-other-windows" #'loom/feature/window:delete-other-windows
  :keys '(((:control #\x) #\1)) :keymap :global :group "windows and workspaces" :help nil :help-order nil
  :mutates nil :prompts '() :needs-region nil :external '() :modes '(:all))
(register-command-spec :feature/window "find-file-other-window" "find-file-other-window" #'loom/feature/window:find-file-other-window
  :keys '(((:control #\x) #\4 #\f)) :keymap :global :group "files and projects"
  :help "C-x 4 f Open in other window" :help-order 51
  :mutates nil :prompts '(:free-string) :needs-region nil :external '() :modes '(:all))
(register-command-spec :feature/window "switch-to-buffer-other-window" "switch-to-buffer-other-window" #'loom/feature/window:switch-to-buffer-other-window
  :keys '(((:control #\x) #\4 #\b)) :keymap :global :group "windows and workspaces"
  :help "C-x 4 b Buffer in other window" :help-order 52
  :mutates nil :prompts '(:completion) :needs-region nil :external '() :modes '(:all))
(register-command-spec :feature/window "scroll-other-window" "scroll-other-window" #'loom/feature/window:scroll-other-window
  :keys '((:control :alt #\v)) :keymap :global :group "movement"
  :help "C-M-v Scroll other window" :help-order 53
  :mutates nil :prompts '() :needs-region nil :external '() :modes '(:all))
(register-command-spec :feature/window "enlarge-window" "enlarge-window" #'loom/feature/window:enlarge-window
  :keys '(((:control #\x) #\^)) :keymap :global :group "windows and workspaces"
  :help "C-x ^ Taller window" :help-order 54
  :mutates nil :prompts '() :needs-region nil :external '() :modes '(:all))
(register-command-spec :feature/window "shrink-window-horizontally" "shrink-window-horizontally" #'loom/feature/window:shrink-window-horizontally
  :keys '(((:control #\x) #\{)) :keymap :global :group "windows and workspaces"
  :help "C-x { Narrower window" :help-order 55
  :mutates nil :prompts '() :needs-region nil :external '() :modes '(:all))
(register-command-spec :feature/window "enlarge-window-horizontally" "enlarge-window-horizontally" #'loom/feature/window:enlarge-window-horizontally
  :keys '(((:control #\x) #\})) :keymap :global :group "windows and workspaces"
  :help "C-x } Wider window" :help-order 56
  :mutates nil :prompts '() :needs-region nil :external '() :modes '(:all))
(register-command-spec :feature/window "balance-windows" "balance-windows" #'loom/feature/window:balance-windows
  :keys '(((:control #\x) #\+)) :keymap :global :group "windows and workspaces"
  :help "C-x + Balance windows" :help-order 57
  :mutates nil :prompts '() :needs-region nil :external '() :modes '(:all))
