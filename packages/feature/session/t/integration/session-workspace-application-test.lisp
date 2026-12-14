
(in-package #:loom/test)

(describe "session application workspace round-trip"
  (it
    "restores every named workspace with its independent layout and active workspace"
    (let* ((main-buffer (make-buffer :name "*main-buffer*" :initial-content "main"))
           (notes-buffer (make-buffer :name "*notes-buffer*" :initial-content "notes"))
           (main-tree (make-window-tree main-buffer 20 8))
           (notes-tree (make-window-tree notes-buffer 20 8))
           (notes-second
             (window-split notes-tree
                           (window-tree-selected-window notes-tree)
                           :vertical))
           (manager
             (make-workspace-manager-from-workspaces
              (list (make-workspace :name "main" :window-tree main-tree)
                    (make-workspace :name "notes" :window-tree notes-tree))
              :current-index 1))
           (state
             (make-editor-state
              :window-tree notes-tree
              :workspaces manager
              :minibuffer (make-minibuffer)
              :keymap (make-keymap)
              :file-tree (make-file-tree "/root/")
              :session (%make-test-editor-session (list main-buffer notes-buffer) :window-tree notes-tree)
              :kill-ring nil
              :recent-files nil
              :bookmarks nil)))
      (setf (window-scroll-line (first (window-tree-windows main-tree))) 2
            (window-scroll-line (first (window-tree-windows notes-tree))) 3
            (window-scroll-line notes-second) 4)
      (window-tree-select-index notes-tree 1)
      (let ((*editor-state* state)
            (loom/core/editor-session:*editor-session*
             (loom/core/editor-session:editor-state-session state)))
        (let ((snapshot (loom/feature/session::%session-snapshot-from-state)))
          (expect (session-snapshot-current-workspace-index snapshot) :to-equal 1)
          (expect (mapcar #'session-workspace-snapshot-name
                          (session-snapshot-workspaces snapshot))
                  :to-equal '("main" "notes"))
          (loom/feature/session::%restore-session-snapshot snapshot)
          (let* ((restored-manager (editor-state-workspaces *editor-state*))
                 (restored-workspaces
                   (workspace-manager-workspaces restored-manager))
                 (restored-main (first restored-workspaces))
                 (restored-notes (second restored-workspaces))
                 (restored-main-tree (workspace-window-tree restored-main))
                 (restored-notes-tree (workspace-window-tree restored-notes))
                 (restored-notes-windows
                   (window-tree-windows restored-notes-tree)))
            (expect (length restored-workspaces) :to-equal 2)
            (expect (workspace-manager-current-index restored-manager) :to-equal 1)
            (expect (workspace-manager-current-name restored-manager) :to-equal "notes")
            (expect (editor-state-window-tree *editor-state*)
                    :to-be restored-notes-tree)
            (expect (length (window-tree-windows restored-main-tree)) :to-equal 1)
            (expect (length restored-notes-windows) :to-equal 2)
            (expect (buffer-name
                     (window-buffer (first (window-tree-windows restored-main-tree))))
                    :to-equal "*main-buffer*")
            (expect (buffer-name (window-buffer (first restored-notes-windows)))
                    :to-equal "*notes-buffer*")
            (expect (window-scroll-line
                     (first (window-tree-windows restored-main-tree)))
                    :to-equal 2)
            (expect (window-scroll-line (first restored-notes-windows)) :to-equal 3)
            (expect (window-scroll-line (second restored-notes-windows)) :to-equal 4)
            (expect (window-tree-selected-index restored-notes-tree) :to-equal 1))))))
  (it "restores independent points in windows sharing a buffer"
    (let* ((buffer (make-buffer :initial-content "abcdef"))
           (tree (make-window-tree buffer 20 8))
           (upper (window-tree-selected-window tree)))
      (loom/core/buffer:buffer-set-point-offset buffer 1)
      (window-split tree upper :horizontal)
      (window-select-next tree)
      (loom/core/buffer:buffer-set-point-offset buffer 4)
      (let* ((layout (loom/feature/session::%session-layout-with-points
                      (loom/feature/session::%session-indexed-layout
                       (window-tree-layout tree) (list buffer))
                      (window-tree-windows tree)))
             (copy (make-buffer :initial-content "abcdef"))
             (restored (loom/feature/session::%session-restore-window-points
                        (make-window-tree-from-layout
                         (loom/feature/session::%restore-session-layout layout (list copy))
                         20 8 :selected-index 0)
                        layout)))
        (loom/core/window-tree:window-tree-activate restored)
        (expect (loom/core/buffer:buffer-point-offset copy) :to-equal 4)
        (window-select-next restored)
        (expect (loom/core/buffer:buffer-point-offset copy) :to-equal 1)))))
