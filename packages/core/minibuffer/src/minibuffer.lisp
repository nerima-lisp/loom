(in-package #:loom/core/minibuffer)

(defstruct (minibuffer (:constructor %make-minibuffer) (:conc-name %minibuffer-))
  (active-p nil)
  activation-token
  (prompt nil)
  (input "")
  (point 0)
  (kill-text "")
  (on-confirm nil)
  (on-cancel nil)
  (on-change nil)
  (on-key nil)
  (completion-function nil)
  (completion-candidates nil)
  (completion-index 0)
  (history nil)
  (message nil))

(defun make-minibuffer (&key history)
  "Create and return a new, inactive minibuffer. HISTORY, when supplied, is
a CL-HISTORY-KIT history object (as created by CL-HISTORY-KIT:MAKE-HISTORY)
used to drive M-p/M-n recall while the minibuffer is active."
  (%make-minibuffer :history history))

(defun minibuffer-active-p (minibuffer)
  "Return true if MINIBUFFER is currently prompting for input, i.e. between
a MINIBUFFER-ACTIVATE call and the matching confirm/cancel."
  (%minibuffer-active-p minibuffer))

(defun minibuffer-prompt-string (minibuffer)
  "Return MINIBUFFER's current prompt text (the string passed to
MINIBUFFER-ACTIVATE), or NIL when MINIBUFFER is not active."
  (when (%minibuffer-active-p minibuffer)
    (%minibuffer-prompt minibuffer)))

(defun minibuffer-input-string (minibuffer)
  "Return the text typed into MINIBUFFER so far in the current activation,
as a string. Returns an empty string when MINIBUFFER is not active."
  (if (%minibuffer-active-p minibuffer)
      (%minibuffer-input minibuffer)
      ""))

(defun minibuffer-message-string (minibuffer)
  "Return the minibuffer's current transient message, or NIL."
  (%minibuffer-message minibuffer))
(defun minibuffer-completion-candidates (minibuffer)
  "Return a copy of the active completion candidates, or NIL."
  (copy-list (%minibuffer-completion-candidates minibuffer)))
(defun minibuffer-completion-index (minibuffer)
  "Return the selected candidate index in MINIBUFFER."
  (%minibuffer-completion-index minibuffer))
(progn
  (defvar *completion-annotations* nil)
  (defun register-completion-annotation (owner name renderer)
    "Register a renderer for prompt NAME, replacing the same name. RENDERER runs while candidates are drawn and must not perform I/O."
    (check-type owner keyword)
    (check-type name string)
    (check-type renderer function)
    (let ((entry (assoc name *completion-annotations* :test #'string=)))
      (if entry
          (setf (cdr entry) (cons owner renderer))
          (push (cons name (cons owner renderer)) *completion-annotations*)))
    renderer)
  (defun minibuffer-completion-annotation (minibuffer candidate)
    "Return CANDIDATE's annotation for MINIBUFFER, or NIL."
    (let ((entry (assoc (minibuffer-prompt-string minibuffer)
                        *completion-annotations* :test #'equal)))
      (when entry (funcall (cddr entry) candidate)))))
(defun minibuffer-input-point (minibuffer)
  "Return the character position of point in MINIBUFFER's current input."
  (%minibuffer-point minibuffer))

(defun minibuffer-activation-token (minibuffer)
  "Return an opaque identity for the current activation, or NIL when inactive.

Compare tokens with EQ to recognize the same prompt even when text changes."
  (%minibuffer-activation-token minibuffer))
