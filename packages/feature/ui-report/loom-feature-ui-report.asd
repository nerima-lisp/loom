(asdf:defsystem "loom-feature-ui-report"
  :depends-on ("loom-core-buffer"
               "loom-core-command"
               "loom-core-editor-session"
               "loom-core-window-tree"
               "loom-feature-buffers")
  :serial t
  :components
  ((:module "src"
    :serial t
    :components
    ((:file "package")
     (:file "domain-capabilities")
     (:file "application-ui-report")
     (:file "command-specs-ui-report")))))

(asdf:defsystem "loom-feature-ui-report/test"
  :pathname "../../../"
  :depends-on ("loom-feature-ui-report" "loom/test-support" "cl-weave")
  :serial t
  :components
  ((:file "packages/feature/ui-report/t/unit/ui-report-test")
   (:file "packages/feature/ui-report/t/unit/terminal-probe-test")))
