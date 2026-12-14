(in-package #:loom/feature/session)

(progn
(defun %auto-index-layout (layout buffers)
  (case (first layout)
    (:leaf
     (list :leaf (or (position (second layout) buffers :test (function eq)) :scratch)
           (third layout)))
    (:split
     (list* :split (second layout)
            (%auto-index-layout (third layout) buffers)
            (%auto-index-layout (fourth layout) buffers)
            (nthcdr 4 layout)))
    (otherwise (error "Unknown automatic session layout"))))
(defun %auto-buffer-snapshot (buffer)
  (multiple-value-bind (line column) (buffer-mark buffer)
    (make-auto-session-file :path (sb-ext:native-namestring (buffer-path buffer))
                            :point-line (buffer-point-line buffer)
                            :point-column (buffer-point-column buffer)
                            :mark-line line :mark-column column)))
(defun %auto-session-from-state ()
  (let* ((manager (%session-workspace-manager))
         (current (%session-current-workspace manager)))
    (%session-sync-active-workspace-tree current)
    (let* ((buffers (remove-if-not (function buffer-path)
                                   (%session-snapshot-buffers manager)))
           (workspaces
             (mapcar (lambda (workspace)
                       (let ((tree (loom/feature/workspace:workspace-window-tree workspace)))
                         (make-session-workspace-snapshot
                          :name (loom/feature/workspace:workspace-name workspace)
                          :layout (%auto-index-layout (window-tree-layout tree) buffers)
                          :selected-window-index (window-tree-selected-index tree))))
                     (loom/feature/workspace:workspace-manager-workspaces manager))))
      (validate-auto-session
       (make-auto-session :files (mapcar (function %auto-buffer-snapshot) buffers)
                          :workspaces workspaces
                          :current-index (loom/feature/workspace:workspace-manager-current-index manager)
                          :recent-files (copy-list (editor-state-recent-files *editor-state*))
                          :command-history (%session-command-history)
                          :file-tree (%session-file-tree-snapshot-from-tree
                                      (loom/core/editor-session:editor-state-file-tree *editor-state*)))))))
(defun save-automatic-session ()
  "Atomically save file-backed editor state for a later automatic restore."
  (%auto-session-write (%auto-session-path) (%auto-session-from-state)))
(defun %auto-restore-layout (layout buffers scratch)
  (case (first layout)
    (:leaf (list :leaf (if (eq (second layout) :scratch) scratch
                            (or (nth (second layout) buffers) scratch))
                 (third layout)))
    (:split (list* :split (second layout)
                   (%auto-restore-layout (third layout) buffers scratch)
                   (%auto-restore-layout (fourth layout) buffers scratch)
                   (nthcdr 4 layout)))))
(defun %auto-install-layout (snapshot buffers scratch)
  (let* ((old-tree (editor-state-window-tree *editor-state*))
         (width (window-tree-width old-tree))
         (height (window-tree-height old-tree))
         (workspaces
           (mapcar (lambda (workspace)
                     (loom/feature/workspace:make-workspace
                      :name (session-workspace-snapshot-name workspace)
                      :window-tree
                      (%session-restore-window-points
                       (make-window-tree-from-layout
                        (%auto-restore-layout (session-workspace-snapshot-layout workspace) buffers scratch)
                        width height :selected-index
                        (session-workspace-snapshot-selected-window-index workspace))
                       (session-workspace-snapshot-layout workspace))))
                   (auto-session-workspaces snapshot)))
         (manager (loom/feature/workspace:make-workspace-manager-from-workspaces
                   workspaces :current-index (auto-session-current-index snapshot)))
         (tree (loom/feature/workspace:workspace-window-tree
                (loom/feature/workspace:workspace-manager-current manager))))
    (multiple-value-bind (file-tree warning)
        (%restore-session-file-tree (auto-session-file-tree snapshot)
                                    (loom/core/editor-session:editor-state-file-tree *editor-state*))
      (when warning (minibuffer-message (editor-state-minibuffer *editor-state*) warning))
      (progn
        (setf (editor-state-workspaces *editor-state*) manager
              (editor-state-window-tree *editor-state*) tree
              (loom/core/editor-session:editor-state-file-tree *editor-state*) file-tree)
        (loom/core/window-tree:window-tree-activate tree)))))
(defun %auto-open-files (snapshot scratch)
  (let ((missing 0) (buffers nil))
    (labels ((next (files)
               (if (null files)
                   (let ((ordered (nreverse buffers)))
                     (setf (editor-state-recent-files *editor-state*)
                           (copy-list (auto-session-recent-files snapshot)))
                     (minibuffer-set-history-entries (editor-state-minibuffer *editor-state*)
                                                     (auto-session-command-history snapshot))
                     (when (some (function identity) ordered)
                       (%auto-install-layout snapshot ordered scratch))
                     (when (plusp missing)
                       (minibuffer-message (editor-state-minibuffer *editor-state*)
                                           (format nil "Skipped ~D missing file(s)" missing))))
                   (let* ((file (first files))
                          (path (auto-session-file-path file))
                          (opening t))
                     (handler-case
                         (if (let ((found (probe-file (loom/core/editor-session:literal-file-path path))))
                               (or (null found) (host-kit:directory-pathname-p found)))
                             (progn (setf opening nil) (incf missing) (push nil buffers) (next (rest files)))
                             (loom/feature/files:find-file-path
                              path :on-display
                              (lambda (buffer)
                                (setf opening nil)
                                (buffer-set-point buffer (auto-session-file-point-line file)
                                                  (auto-session-file-point-column file))
                                (when (auto-session-file-mark-line file)
                                  (buffer-set-mark buffer (auto-session-file-mark-line file)
                                                   (auto-session-file-mark-column file)))
                                (push buffer buffers)
                                (next (rest files)))))
                       (error (condition)
                         (if opening
                             (progn (incf missing) (push nil buffers) (next (rest files)))
                             (error condition))))))))
      (next (auto-session-files snapshot)))))
(defun restore-automatic-session () "Restore a prior automatic session from disk when one exists." (let ((path (%auto-session-path)) (started nil)) (if (probe-file path) (handler-case (let* ((snapshot (%auto-session-read path)) (scratch (loom/feature/buffers:ensure-result-buffer (editor-state-session *editor-state*) "*scratch*"))) (setf started t) (values (%auto-open-files snapshot scratch) :started)) (error (condition) (values (minibuffer-message (editor-state-minibuffer *editor-state*) (format nil "Cannot restore session: ~A" condition)) (if started :started :unreadable)))) (values nil :missing)))))
