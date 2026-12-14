(in-package #:loom)

(defun execute-extended-command ()
  "Prompt for a registered command and execute it (M-x)."
  (let ((prefix-argument loom/core/command:*current-prefix-argument*)
        (command-route loom/core/command:*current-command-route*))
    (with-prompts (minibuffer (editor-state-minibuffer *editor-state*)
                   :on-cancel (minibuffer-message minibuffer "Quit"))
        ((input "M-x "
                :completion-function
                (lambda (input)
                  (declare (ignore input))
                  (loom/core/command:command-completion-names ""))))
      (let ((spec (loom/core/command:find-extended-command-spec input)))
        (if spec
            (let ((loom/core/command:*current-prefix-argument* prefix-argument))
              (invoke-command
               (loom/core/command:command-spec-id spec)
               (if (eq command-route :macro)
                   :macro
                   :mx)))
            (minibuffer-message
             minibuffer
             (format nil "Unknown command: ~A" input)))))))
(eval-when (:load-toplevel :execute)
  (loom/core/minibuffer:register-completion-annotation
   :core/command "M-x "
   (lambda (candidate)
     (let ((spec (loom/core/command:find-extended-command-spec candidate)))
       (when spec
         (loom/core/command:command-spec-annotation
          spec
          (loom/core/window-tree:window-buffer
           (loom/core/window-tree:window-tree-selected-window
            (editor-state-window-tree *editor-state*)))))))))
