(defpackage #:loom/feature/ui-report
  (:use #:cl)
  (:export #:+probe-budget-milliseconds+
           #:terminal-capabilities
           #:make-terminal-capabilities
           #:capabilities-da1-parameters
           #:capabilities-da1-replied-p
           #:capabilities-background
           #:capabilities-theme
           #:capabilities-ambiguous-width
           #:capabilities-kitty-id
           #:capabilities-kitty-reply
           #:capabilities-sync-state
           #:*terminal-capabilities*
           #:record-terminal-capabilities
           #:l1-enabled-p
           #:l3-enabled-p
           #:synchronized-output-p
           #:terminal-capabilities-report
           #:loom-ui-report))
