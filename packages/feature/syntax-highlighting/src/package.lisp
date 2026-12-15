(defpackage #:loom/feature/syntax-highlighting
            (:use #:cl)
            (:import-from #:loom/feature/mode
                          #:buffer-truncate-lines-p
                          #:major-mode-comment-prefix
                          #:major-mode-from-name
                          #:major-mode-keywords)
            (:export #:syntax-token
                     #:syntax-token-p
                     #:syntax-token-kind
                     #:syntax-token-text
                     #:syntax-highlight-line
                     #:make-syntax-line-cache
                     #:syntax-line-cache-mode
                     #:syntax-line-cache-version
                     #:syntax-line-cache-invalidate
                     #:syntax-cached-line-tokens
                     #:syntax-cached-forms-at
                     #:syntax-highlight-line-for-mode
                     #:syntax-draw-highlighted-line
                     #:syntax-draw-buffer
                     #:register-renderer-operation-provider
                     #:call-renderer-operation)
            (:import-from #:loom/core/buffer
                          #:buffer-major-mode
                          #:buffer-line
                          #:buffer-visible-line
                          #:buffer-visible-line-count))
