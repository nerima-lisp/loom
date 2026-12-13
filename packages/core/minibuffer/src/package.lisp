(defpackage #:loom/core/minibuffer
  (:use #:cl)
  (:export
   #:minibuffer
   #:minibuffer-p
   #:make-minibuffer
   #:minibuffer-active-p
   #:minibuffer-activation-token
   #:minibuffer-prompt-string
   #:minibuffer-input-string
   #:minibuffer-input-point
   #:minibuffer-completion-candidates
   #:minibuffer-completion-index
   #:register-completion-annotation
   #:minibuffer-completion-annotation
   #:minibuffer-message-string
   #:minibuffer-activate
   #:minibuffer-deactivate
   #:minibuffer-set-prompt
   #:minibuffer-message
   #:minibuffer-log-message
   #:register-message-sink
   #:minibuffer-history-entries
   #:minibuffer-set-history-entries
   #:minibuffer-complete
   #:minibuffer-handle-key
   #:with-prompts))
