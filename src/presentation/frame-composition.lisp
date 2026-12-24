(in-package #:loom)

(defun compose-frame (editor-state)
  "Compose the current editor frame and return its immutable cell snapshot."
  (loom/core/buffer:with-buffer-visible-line-index-cache
    (let* ((*editor-state* editor-state)
           (renderer (editor-state-renderer editor-state))
           (width (loom-renderer-width renderer))
           (height (loom-renderer-height renderer))
           (file-tree (editor-state-file-tree editor-state))
           (file-tree-visible
             (loom/feature/file-tree:file-tree-visible-p file-tree))
           (window-tree (editor-state-window-tree editor-state))
           (workspace-manager (editor-state-workspaces editor-state))
           (workspace-name
             (and workspace-manager
                  (loom/feature/workspace:workspace-manager-current-name
                   workspace-manager)))
           (buffer-cell-function (function %layout-buffer-cell)))
      (multiple-value-bind (content-height minibuffer-row file-tree-width
                            window-area-width)
          (%layout-compute-regions width height file-tree-visible)
        (loom-renderer-clear renderer)
        (loom-renderer-clear-links renderer)
        (loom-renderer-clear-images renderer)
        (%layout-draw-frame-content renderer file-tree file-tree-visible
                                    file-tree-width window-area-width content-height
                                    window-tree buffer-cell-function workspace-name)
        (%layout-draw-frame-footer renderer editor-state width minibuffer-row)
        (let ((cursor (editor-cursor editor-state)))
          (loom/core/editor-session:make-frame-snapshot
           width height (%loom-renderer-frame-cells renderer)
           :cursor
           (list (cl-tty-kit:cursor-x cursor)
                 (cl-tty-kit:cursor-y cursor)
                 (cl-tty-kit:cursor-visible-p cursor))))))))

(defun %layout-draw-frame-footer (renderer editor-state width minibuffer-row)
  (let* ((minibuffer (editor-state-minibuffer editor-state))
         (window (loom/core/window-tree:window-tree-selected-window
                  (editor-state-window-tree editor-state)))
         (buffer (and window (loom/core/window-tree:window-buffer window))))
    (if (or (minibuffer-active-p minibuffer) (minibuffer-message-string minibuffer)
            (null buffer))
        (%layout-draw-minibuffer renderer minibuffer width minibuffer-row)
        (let ((diagnostic
                (find-if (lambda (item)
                           (let ((span (%layout-lsp-diagnostic-span buffer item))
                                 (point (buffer-point-offset buffer)))
                             (and span (<= (buffer-span-start span) point)
                                  (< point (buffer-span-end span)))))
                         (stable-sort (copy-list (%layout-buffer-diagnostics buffer)) (function <)
                                      :key (lambda (item)
                                             (%layout-diagnostic-severity item))))))
          (if diagnostic
              (let* ((message (loom/feature/lsp:lsp-diagnostic-message diagnostic))
                     (first-line (subseq message 0 (position #\Newline message))))
                (loom-renderer-write-string renderer 0 minibuffer-row
                  (loom-renderer-truncate-string renderer first-line width)))
              (%layout-draw-minibuffer renderer minibuffer width minibuffer-row))))))

(defun %layout-draw-frame-content (renderer file-tree file-tree-visible
                                    file-tree-width window-area-width
                                    content-height window-tree buffer-cell-function
                                    &optional workspace-name)
  (when file-tree-visible
    (%layout-draw-file-tree renderer file-tree file-tree-width content-height))
  (loom/core/window-tree:window-tree-resize
   window-tree window-area-width content-height)
  (dolist (window (loom/core/window-tree:window-tree-windows window-tree))
    (%layout-keep-point-visible renderer window))
  (%layout-draw-windows renderer window-tree file-tree-width
                        buffer-cell-function workspace-name))

(eval-when (:load-toplevel :execute)
  (setf *layout-buffer-cell-function* (function %layout-buffer-cell)
        *startup-load-user-init-function*
        (lambda ()
          (loom/feature/user-init:load-user-init))
        *startup-renderer-invalidate-function*
        (lambda (state)
          (loom-renderer-invalidate (editor-state-renderer state)))
        loom/feature/files:*screen-overwritten-function*
        (lambda ()
          (when *editor-state*
            (funcall *startup-renderer-invalidate-function* *editor-state*))))
  (loom/core/editor-session:register-hit-test-provider
   :core/presentation 0 (function %presentation-hit-test-provider)))
