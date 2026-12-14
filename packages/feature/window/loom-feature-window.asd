(asdf:defsystem "loom-feature-window"
  :depends-on ("loom-core-buffer"
               "loom-core-editor-session"
               "loom-core-minibuffer"
               "loom-core-window-tree"
               "loom-core-command"
               "loom-feature-buffers"
               "loom-feature-files")
  :serial t
  :components
  ((:module "src"
    :serial t
    :components
    ((:file "package")
     (:file "application-commands-window")
     (:file "application-commands-window-scroll")
     (:file "application-commands-window-other")
     (:file "application-commands-window-resize")
     (:file "command-specs-window")
     (:file "command-specs-window-scroll")))))

(asdf:defsystem "loom-feature-window/test"
  :depends-on ("loom-feature-window" "loom/test-support" "cl-weave")
  :serial t
  :components
  ((:module "t"
    :serial t
    :components
    ((:module "integration"
      :serial t
      :components
      ((:file "commands-window-test")
       (:file "commands-window-resize-test")
       (:file "commands-window-other-test")))))))
