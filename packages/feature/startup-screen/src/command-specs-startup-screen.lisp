(in-package #:loom/core/command)

(register-command-spec :feature/startup-screen
                       "startup-screen"
                       "startup-screen"
                       (function loom/feature/startup-screen:startup-screen)
                       :keys
                       nil
                       :keymap
                       :global
                       :group
                       "ui and lifecycle"
                       :help
                       "M-x startup-screen Show startup screen"
                       :help-order
                       50
                       :mutates
                       nil
                       :prompts
                       nil
                       :needs-region
                       nil
                       :external
                       nil
                       :modes
                       (quote (:all)))

(register-command-spec :feature/startup-screen
                       "startup-screen-visit"
                       "startup-screen-visit"
                       (function
                        loom/feature/startup-screen:startup-screen-visit)
                       :keys
                       (quote ((:enter)))
                       :keymap
                       :startup-screen-local
                       :group
                       "startup screen"
                       :help
                       nil
                       :help-order
                       nil
                       :mutates
                       nil
                       :prompts
                       nil
                       :needs-region
                       nil
                       :external
                       nil
                       :modes
                       (quote (:startup-screen)))

(loom/feature/mode:register-major-mode :startup-screen
                                       :name
                                       "Startup"
                                       :keybindings
                                       (list
                                        (cons :enter
                                              (function
                                               loom/feature/startup-screen:startup-screen-visit))))
