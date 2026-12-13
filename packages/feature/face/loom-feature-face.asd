(asdf:defsystem "loom-feature-face"
  :depends-on ("cl-tty-kit")
  :serial t
  :components ((:file "src/package") (:file "src/domain-face") (:file "src/application-face")))

(asdf:defsystem "loom-feature-face/test"
  :pathname "../../../"
  :depends-on ("loom-feature-face" "loom/test-support" "cl-weave")
  :serial t
  :components ((:file "t/unit/face-test")))
