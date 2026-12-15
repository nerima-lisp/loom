(asdf:defsystem "loom-feature-image"
  :depends-on ("sb-posix"
               "cl-deflate-kit"
               "loom-core-buffer"
               "loom-core-editor-session"
               "cl-tty-kit")
  :serial t
  :components
  ((:module "src"
    :serial t
    :components
    ((:file "package")
     (:file "domain-png")
     (:file "domain-image-pixels")
     (:file "domain-image-links")
     (:file "infrastructure-image-file")
     (:file "application-image-sequence")
     (:file "application-image-cache")))))

(asdf:defsystem "loom-feature-image/test"
  :pathname "../../../"
  :depends-on ("loom-feature-image" "loom/test-support" "cl-weave")
  :serial t
  :components
  ((:file "packages/feature/image/t/unit/png-test")
   (:file "packages/feature/image/t/unit/image-links-test")
   (:file "packages/feature/image/t/unit/image-cache-test")))
