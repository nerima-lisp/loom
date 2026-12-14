(in-package #:loom/feature/ui-report)

(defconstant +probe-budget-milliseconds+ 100
  "Longest the startup probe waits for terminal replies, in milliseconds.")

(defstruct (terminal-capabilities (:conc-name capabilities-))
  "What the startup probe learned, kept as the raw replies so the report can
state why each layer is on or off."
  (da1-parameters nil)
  (da1-replied-p nil)
  (background nil)
  (theme :dark)
  (ambiguous-width nil)
  (kitty-id nil)
  (kitty-reply nil)
  (sync-state nil)
  (color-depth :16)
  (colorterm nil)
  (term nil))

(defvar *terminal-capabilities* nil
  "The TERMINAL-CAPABILITIES recorded by the last startup probe, or NIL.")

(defun record-terminal-capabilities (capabilities)
  (setf *terminal-capabilities* capabilities))

(defun l1-enabled-p (capabilities)
  (eql 1 (capabilities-ambiguous-width capabilities)))

(defun %kitty-ok-p (capabilities)
  (let ((reply (capabilities-kitty-reply capabilities)))
    (and reply (eq (car reply) :ok))))

(defun %sixel-p (capabilities)
  (and (member 4 (capabilities-da1-parameters capabilities)) t))

(defun l3-enabled-p (capabilities)
  (or (%kitty-ok-p capabilities) (%sixel-p capabilities)))

(defun synchronized-output-p (capabilities)
  (and (member (capabilities-sync-state capabilities) '(:set :reset :permanently-set)) t))

(defun %state-text (state)
  (substitute #\Space #\- (string-downcase (symbol-name state))))

(defun %l1-line (capabilities)
  (let ((width (capabilities-ambiguous-width capabilities)))
    (cond ((null width)
           (format nil "L1 Unicode lines: disabled (no cursor position report within ~Dms)"
                   +probe-budget-milliseconds+))
          ((= width 1)
           (format nil "L1 Unicode lines: enabled (ambiguous-width character measured 1 column; CPR column ~D)"
                   (1+ width)))
          (t
           (format nil "L1 Unicode lines: disabled (ambiguous-width character measured ~D columns; CPR column ~D)"
                   width (1+ width))))))

(defun %kitty-text (capabilities)
  (let ((reply (capabilities-kitty-reply capabilities)))
    (cond ((null reply) "no reply")
          ((eq (car reply) :ok)
           (format nil "replied OK, id ~D" (capabilities-kitty-id capabilities)))
          (t (format nil "replied error ~A" (cdr reply))))))

(defun %sixel-text (capabilities)
  (cond ((not (capabilities-da1-replied-p capabilities)) "no DA1 reply")
        ((%sixel-p capabilities) "DA1 parameter 4 present")
        (t "DA1 parameters lack 4")))

(defun %l3-line (capabilities)
  (format nil "L3 Images: ~:[disabled~;enabled~] (kitty: ~A; sixel: ~A)"
          (l3-enabled-p capabilities)
          (%kitty-text capabilities)
          (%sixel-text capabilities)))

(defun %sync-line (capabilities)
  (let ((state (capabilities-sync-state capabilities)))
    (if state
        (format nil "Synchronized output: ~:[unsupported~;supported~] (DECRQM 2026 replied ~A)"
                (synchronized-output-p capabilities) (%state-text state))
        (format nil "Synchronized output: unsupported (no DECRQM 2026 reply within ~Dms)"
                +probe-budget-milliseconds+))))

(defun %depth-line (capabilities)
  (let ((colorterm (or (capabilities-colorterm capabilities) "unset"))
        (term (or (capabilities-term capabilities) "unset")))
    (ecase (capabilities-color-depth capabilities)
      (:truecolor (format nil "Color depth: truecolor (COLORTERM=~A)" colorterm))
      (:256 (format nil "Color depth: 256 colors (TERM=~A contains 256color)" term))
      (:16 (format nil "Color depth: 16 colors (COLORTERM=~A is not truecolor or 24bit; TERM=~A lacks 256color)"
                   colorterm term)))))

(defun %background-line (capabilities)
  (let ((theme (string-downcase (symbol-name (capabilities-theme capabilities))))
        (background (capabilities-background capabilities)))
    (if background
        (format nil "Background: ~A (OSC 11 replied rgb ~{~D~^,~})" theme background)
        (format nil "Background: ~A (no OSC 11 reply within ~Dms; default)"
                theme +probe-budget-milliseconds+))))

(defun %da1-line (capabilities)
  (if (capabilities-da1-replied-p capabilities)
      (format nil "DA1: replied (parameters ~{~D~^;~})" (capabilities-da1-parameters capabilities))
      (format nil "DA1: no reply within ~Dms" +probe-budget-milliseconds+)))

(defun terminal-capabilities-report (capabilities)
  "Return the text of the UI report for CAPABILITIES, one result per line with
its reason in parentheses."
  (if (null capabilities)
      (format nil "Loom UI report~%No terminal probe ran in this session.~%")
      (format nil "Loom UI report~%~{~A~%~}"
              (list "L0 ASCII: enabled (always available)"
                    (%l1-line capabilities)
                    "L2 Icons and Powerline: enabled (always on; not detected)"
                    (%l3-line capabilities)
                    (%sync-line capabilities)
                    (%depth-line capabilities)
                    (%background-line capabilities)
                    (%da1-line capabilities)))))
