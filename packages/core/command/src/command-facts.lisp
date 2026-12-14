(in-package #:loom/core/command)

(cl-prolog-kit:define-rulebase *command-fact-rulebase*
  ((confirmation :save 2 "Save ~A? [s]ave [d]iscard [c]ancel " "sdc"))
  ((confirmation :discard 2 "Discard changes to ~A? [d]iscard [c]ancel " "dc"))
  ((confirmation :overwrite 2 "File changed on disk. [o]verwrite [c]ancel " "oc"))
  ((confirmation :parent 1 "Parent directory does not exist. Create it? [y]es [n]o " "yn"))
  ((confirmation :revert 2 "Discard local changes and revert ~A? [r]evert [c]ancel " "rc"))
  ((confirmation :reload 2 "File changed on disk. [r]eload (discard local edits), [k]eep, [c]ancel: ~A " "rkc"))
  ((confirmation :save-some 1 "Save file ~A? [y]es [n]o [!]all [q]uit " "yn!q"))
  ((confirmation :recover 1 "Recover from ~(~A~) (~A newer)? [r]ecover [d]iff [i]gnore " "rdi"))
  ((confirmation :lsp 3 "Run discovered LSP command? Type yes: " nil))
  ((confirmation :git-discard 3 "Discard unstaged changes to ~A? Type yes: " nil))
  ((availability-gate ?id ?mutates ?needs-region ?modes :wrong-mode)
   (:when (and ?modes (not (member :all ?modes)))))
  ((availability-gate ?id ?mutates ?needs-region ?modes :read-only)
   (:when (and (eq ?mutates :yes) (not (equal ?id "load-session")))))
  ((availability-gate ?id ?mutates ?needs-region ?modes :no-region)
   (:when (eq ?needs-region :yes))))

(defvar *confirmation-table*
  (let ((table (make-hash-table :test (function eq))))
    (dolist (solution (cl-prolog-kit:query-prolog
                       *command-fact-rulebase*
                       (quote (confirmation ?name ?tier ?format ?keys))))
      (flet ((value (variable) (cdr (assoc variable solution))))
        (setf (gethash (value (quote ?name)) table)
              (list (value (quote ?tier)) (value (quote ?format)) (value (quote ?keys))))))
    table)
  "Confirmation name to (TIER FORMAT KEYS), folded from the rulebase at load time.")

(defun confirmation-fact (name)
  "Return (VALUES TIER FORMAT KEYS) for confirmation NAME without querying the rulebase."
  (let ((entry (gethash name *confirmation-table*)))
    (unless entry (error "Unknown confirmation: ~S" name))
    (values-list entry)))

(defun command-availability-gates (id mutates needs-region modes)
  "Return the gate keywords the rulebase derives for one command's metadata.
Called once at registration; the result is stored on the command record."
  (when (or mutates needs-region (and modes (not (member :all modes))))
    (mapcar (lambda (solution) (cdr (assoc (quote ?gate) solution)))
            (cl-prolog-kit:query-prolog
             *command-fact-rulebase*
             (list (quote availability-gate) id (if mutates :yes :no)
                   (if needs-region :yes :no) modes (quote ?gate))))))
