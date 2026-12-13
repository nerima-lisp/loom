(asdf:defsystem "loom-feature-key-hint"
  :depends-on ("loom-core-command" "loom-core-editor-session" "loom-feature-face")
  :serial t
  :components ((:file "src/package") (:file "src/application-key-hint")))
(asdf:defsystem "loom-feature-key-hint/test"
  :depends-on ("loom-feature-key-hint" "loom/test-support" "cl-weave")
  :serial t
  :components ((:file "t/unit/key-hint-test")))
