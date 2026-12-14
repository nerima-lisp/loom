(defpackage #:loom/feature/window
  (:use #:cl)
  (:import-from #:loom/core/buffer
                #:buffer-name
                #:buffer-visible-line-count)
  (:import-from #:loom/core/command
                #:*current-prefix-argument*
                #:repeat-command)
  (:import-from #:loom/core/editor-session
                #:*editor-session*
                #:*editor-state*
                #:editor-state-minibuffer
                #:editor-state-window-tree)
  (:import-from #:loom/core/minibuffer
                #:minibuffer-message
                #:with-prompts)
  (:import-from #:loom/feature/buffers
                #:find-buffer-by-name
                #:registered-buffers
                #:run-buffer-switch-guard)
  (:import-from #:loom/feature/files
                #:find-file-path)
  (:import-from #:loom/core/window-tree
                #:make-window-tree
                #:window-tree-windows
                #:window-tree-selected-window
                #:window-tree-layout
                #:make-window-tree-from-layout
                #:window-tree-selected-index
                #:window-tree-select-index
                #:window-tree-width
                #:window-tree-height
                #:window-split
                #:window-select-next
                #:window-delete
                #:window-delete-other-windows
                #:window-buffer
                #:window-set-buffer
                #:window-scroll-line
                #:window-scroll-column
                #:window-scroll-sub-row
                #:window-x
                #:window-y
                #:window-width
                #:window-height
                #:window-tree-resize
                #:window-enlarge
                #:window-tree-balance
                #:window-point-offset
                #:window-set-point-offset)
  (:export #:split-window-below
           #:split-window-right
           #:other-window
           #:delete-window
           #:delete-other-windows
           #:scroll-up-command
           #:scroll-down-command
           #:scroll-other-window
           #:find-file-other-window
           #:switch-to-buffer-other-window
           #:enlarge-window
           #:shrink-window-horizontally
           #:enlarge-window-horizontally
           #:balance-windows))
