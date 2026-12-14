(in-package #:loom/feature/buffers)

(progn
  (defparameter *confirmation-specs*
    (quote ((:save 2 "Save ~A? [s]ave [d]iscard [c]ancel " "sdc")
            (:discard 2 "Discard changes to ~A? [d]iscard [c]ancel " "dc")
            (:overwrite 2 "File changed on disk. [o]verwrite [c]ancel " "oc")
            (:parent 1 "Parent directory does not exist. Create it? [y]es [n]o " "yn")
            (:revert 2 "Discard local changes and revert ~A? [r]evert [c]ancel " "rc")
            (:reload 2 "File changed on disk. [r]eload (discard local edits), [k]eep, [c]ancel: ~A " "rkc")
            (:save-some 1 "Save file ~A? [y]es [n]o [!]all [q]uit " "yn!q")
            (:recover 1 "Recover from ~(~A~) (~A newer)? [r]ecover [d]iff [i]gnore " "rdi")
            (:lsp 3 "Run discovered LSP command? Type yes: " nil)
            (:git-discard 3 "Discard unstaged changes to ~A? Type yes: " nil))))
  (defun confirmation-spec (owner name &rest arguments)
    "Return prompt, tier and allowed keys for OWNER and NAME without I/O."
    (check-type owner keyword)
    (let ((entry (assoc name *confirmation-specs*)))
      (unless entry (error "Unknown confirmation: ~S" name))
      (values (apply (function format) nil (third entry) arguments)
              (second entry) (fourth entry))))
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
