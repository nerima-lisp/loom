(in-package #:loom/feature/session)

(defun %session-indexed-layout (layout buffers)
  "Replace each buffer in LAYOUT with its index in BUFFERS."
  (case (first layout)
    (:leaf
     (let ((index (position (second layout) buffers :test #'eq)))
       (unless index
         (error "session snapshot: layout references an unregistered buffer ~S"
                (second layout)))
       (list :leaf index (third layout))))
    (:split
     (list* :split
            (second layout)
            (%session-indexed-layout (third layout) buffers)
            (%session-indexed-layout (fourth layout) buffers)
            (nthcdr 4 layout)))
    (otherwise
     (error "session snapshot: unknown window layout node ~S" layout))))
(defun %session-layout-with-points (layout windows)
  (let ((remaining windows))
    (labels ((add-points (node)
               (case (first node)
                 (:leaf (append node (list (loom/core/window-tree:window-point-offset
                                            (pop remaining)))))
                 (:split (list* :split (second node)
                                (add-points (third node))
                                (add-points (fourth node))
                                (nthcdr 4 node))))))
      (add-points layout))))
(defun %session-restore-window-points (tree layout)
  (loom/core/window-tree:window-tree-deactivate tree)
  (let ((windows (loom/core/window-tree:window-tree-windows tree)))
    (labels ((restore-points (node)
               (case (first node)
                 (:leaf (let ((window (pop windows)))
                          (when (fourth node)
                            (loom/core/window-tree:window-set-point-offset window (fourth node)))))
                 (:split (restore-points (third node))
                         (restore-points (fourth node))))))
      (restore-points layout)))
  tree)

(defun %restore-session-layout (layout buffers)
  "Replace buffer indexes in indexed LAYOUT with restored BUFFERS."
  (case (first layout)
    (:leaf
     (list :leaf (nth (second layout) buffers) (third layout)))
    (:split
     (list* :split
            (second layout)
            (%restore-session-layout (third layout) buffers)
            (%restore-session-layout (fourth layout) buffers)
            (nthcdr 4 layout)))
    (otherwise
     (error "session restore: unknown window layout node ~S" layout))))

(defun %session-workspace-manager ()
  "Return the workspace manager owned by the live editor state."
  (or (editor-state-workspaces *editor-state*)
      (error "Editor state has no workspace manager")))

(defun %session-workspace-live-buffers (manager)
  "Return buffers displayed by every workspace in MANAGER."
  (mapcan (lambda (workspace)
            (mapcar #'loom/core/window-tree:window-buffer
                    (loom/core/window-tree:window-tree-windows
                     (loom/feature/workspace:workspace-window-tree workspace))))
          (loom/feature/workspace:workspace-manager-workspaces manager)))

(defun %session-workspace-snapshots (manager buffers)
  "Convert every live workspace view to an indexed session snapshot."
  (mapcar
   (lambda (workspace)
     (let ((tree (loom/feature/workspace:workspace-window-tree workspace)))
       (make-session-workspace-snapshot
        :name (loom/feature/workspace:workspace-name workspace)
        :layout (%session-layout-with-points
                 (%session-indexed-layout (loom/core/window-tree:window-tree-layout tree) buffers)
                 (loom/core/window-tree:window-tree-windows tree))
        :selected-window-index
        (loom/core/window-tree:window-tree-selected-index tree))))
   (loom/feature/workspace:workspace-manager-workspaces manager)))

(defun %session-restorable-workspaces (snapshot buffers width height)
  "Build fresh workspace views from SNAPSHOT and restored BUFFERS."
  (let ((snapshots (session-snapshot-workspaces snapshot)))
    (mapcar
     (lambda (workspace-snapshot)
       (loom/feature/workspace:make-workspace
        :name (session-workspace-snapshot-name workspace-snapshot)
        :window-tree
        (%session-restore-window-points
         (make-window-tree-from-layout
          (%restore-session-layout (session-workspace-snapshot-layout workspace-snapshot) buffers)
          width height :selected-index
          (session-workspace-snapshot-selected-window-index workspace-snapshot))
         (session-workspace-snapshot-layout workspace-snapshot))))
     snapshots)))
