(asdf:defsystem "loom-feature-startup-screen"
    :depends-on ("loom-core-buffer" "loom-core-window-tree"
                                    "loom-core-editor-session"
                                    "loom-core-command"
                                    "loom-feature-buffers"
                                    "loom-feature-files"
                                    "loom-feature-lifecycle"
                                    "loom-feature-project"
                                    "loom-feature-session"
                                    "loom-feature-mode")
    :serial t
    :components ((:module "src"
                          :serial
                          t
                          :components
                          ((:file "package")
                           (:file "application-startup-screen")
                           (:file "infrastructure-startup-screen-sources")
                           (:file "command-specs-startup-screen")))))

(asdf:defsystem "loom-feature-startup-screen/test"
    :depends-on ("loom-feature-startup-screen" "loom/test-support" "cl-weave")
    :serial t
    :components ((:file "t/integration/startup-screen-test")))
