(in-package #:loom/feature/buffers)

(progn
  (defun confirmation-spec (owner name &rest arguments)
    "Return prompt, tier and allowed keys for OWNER and NAME without I/O."
    (check-type owner keyword)
    (multiple-value-bind (tier control keys) (loom/core/command:confirmation-fact name)
      (values (apply (function format) nil control arguments) tier keys)))
  (defun activate-confirmation (owner minibuffer name &key arguments on-confirm on-cancel on-key)
    "Activate OWNER confirmation NAME in MINIBUFFER without performing I/O."
    (multiple-value-bind (prompt tier keys)
        (apply (function confirmation-spec) owner name arguments)
      (minibuffer-activate minibuffer prompt
                           :input-kind (when (< tier 3) :char)
                           :allowed-characters keys
                           :default-character (when (= tier 1) (char keys 0))
                           :on-confirm on-confirm :on-cancel on-cancel :on-key on-key)))
  (defun quit-buffer-list ()
    "Return displayed and registered buffers with duplicates removed."
    (let ((displayed
           (mapcar (function loom/core/window-tree:window-buffer)
                   (loom/core/window-tree:window-tree-windows
                    (editor-state-window-tree *editor-state*))))
          (registered
           (copy-list (loom/feature/buffers:registered-buffers *editor-session*))))
      (remove-duplicates (append displayed registered) :test (function eq)))))
