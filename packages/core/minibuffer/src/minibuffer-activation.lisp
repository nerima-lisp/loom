(in-package #:loom/core/minibuffer)
(declaim (ftype (function (t t t t t t) t) %minibuffer-handle-char-event))
(defvar *message-sinks* nil)
(defun register-message-sink (owner function)
  "Register FUNCTION to receive minibuffer messages for OWNER.

OWNER must be a keyword. A later registration for the same owner replaces its
function without changing its position. Sinks receive message text in
registration order. Callback errors propagate and stop dispatch."
  (unless (keywordp owner)
    (error "Message sink owner must be a keyword: ~S" owner))
  (check-type function function)
  (let ((entry (assoc owner *message-sinks* :test (function eq))))
    (if entry
        (setf (cdr entry) function)
        (setf *message-sinks*
              (append *message-sinks* (list (cons owner function))))))
  function)

(defun %minibuffer-deactivate (minibuffer)
  "Reset MINIBUFFER to the inactive state, discarding prompt/input/callbacks."
  (setf (%minibuffer-active-p minibuffer) nil
        (%minibuffer-activation-token minibuffer) nil
        (%minibuffer-prompt minibuffer) nil
        (%minibuffer-input minibuffer) ""
        (%minibuffer-point minibuffer) 0
        (%minibuffer-on-confirm minibuffer) nil
        (%minibuffer-on-cancel minibuffer) nil
        (%minibuffer-on-change minibuffer) nil
        (%minibuffer-on-key minibuffer) nil
        (%minibuffer-completion-function minibuffer) nil
        (%minibuffer-completion-candidates minibuffer) nil)
  (let ((history (%minibuffer-history minibuffer)))
    (when history
      (history-kit:history-reset-navigation history)))
  minibuffer)
(defun minibuffer-deactivate (minibuffer)
  "Deactivate MINIBUFFER, clearing prompt/input and callbacks without invoking them. Returns MINIBUFFER."
  (%minibuffer-deactivate minibuffer))

(defun %minibuffer-validate-function-option (value name)
  (when (and value (not (functionp value)))
    (error "~A must be a function or NIL: ~S" name value))
  value)

(defun minibuffer-activate (minibuffer prompt &key on-confirm on-cancel on-change on-key completion-function input-kind allowed-characters default-character)
  "Begin an interactive input session in MINIBUFFER, displaying PROMPT and
accepting keystrokes via MINIBUFFER-HANDLE-KEY. ON-CONFIRM is called with the
confirmed input string, and ON-CANCEL is called with no arguments. ON-CHANGE
is called after each edit. ON-KEY runs before default handling and consumes
the event when it returns true. In :CHAR mode, C-g cancels before ON-KEY runs.
COMPLETION-FUNCTION is called with current input and returns candidate strings
used by Tab completion.
When INPUT-KIND is :CHAR, the first allowed unmodified character is confirmed
immediately without RET. ALLOWED-CHARACTERS, when supplied, is a string of
accepted characters; otherwise any unmodified character is accepted. Accepting
a :CHAR prompt does not call ON-CHANGE. Invalid events leave the prompt active
and show input guidance. DEFAULT-CHARACTER, when supplied, is selected by RET.
Returns MINIBUFFER without performing I/O."
  (%minibuffer-validate-function-option completion-function ":completion-function")
  (%minibuffer-validate-function-option on-change ":on-change")
  (%minibuffer-validate-function-option on-key ":on-key")
  (unless (or (null input-kind) (eq input-kind :char))
    (error "INPUT-KIND must be NIL or :CHAR: ~S" input-kind))
  (progn (unless (or (null allowed-characters) (stringp allowed-characters)) (error "ALLOWED-CHARACTERS must be a string or NIL: ~S" allowed-characters)) (when default-character (unless (and (eq input-kind :char) (characterp default-character) (or (null allowed-characters) (find default-character allowed-characters))) (error "Invalid DEFAULT-CHARACTER: ~S" default-character))))
  (let ((history (%minibuffer-history minibuffer)))
    (when history
      (history-kit:history-reset-navigation history)))
  (setf (%minibuffer-active-p minibuffer) t
        (%minibuffer-activation-token minibuffer) (gensym "MINIBUFFER-ACTIVATION-")
        (%minibuffer-prompt minibuffer) prompt
        (%minibuffer-input minibuffer) ""
        (%minibuffer-point minibuffer) 0
        (%minibuffer-on-confirm minibuffer) on-confirm
        (%minibuffer-on-cancel minibuffer) on-cancel
        (%minibuffer-on-change minibuffer) on-change
        (%minibuffer-on-key minibuffer)
        (if (eq input-kind :char)
            (lambda (key-event)
              (%minibuffer-handle-char-event minibuffer key-event prompt allowed-characters default-character on-key))
            on-key)
        (%minibuffer-completion-function minibuffer) completion-function
        (%minibuffer-completion-candidates minibuffer) nil
        (%minibuffer-message minibuffer) nil)
  minibuffer)

(defun minibuffer-set-prompt (minibuffer prompt)
  "Replace an active MINIBUFFER's PROMPT without disturbing its input.

A prompt that reports state -- incremental search saying it is now failing --
has to change mid-session, and it cannot use MINIBUFFER-MESSAGE for that: the
message line is the same row the active prompt occupies. Inactive minibuffers
ignore this. Returns MINIBUFFER."
  (when (%minibuffer-active-p minibuffer)
    (setf (%minibuffer-prompt minibuffer) prompt))
  minibuffer)

(defun minibuffer-message (minibuffer text)
  "Display TEXT in MINIBUFFER, or clear its message when TEXT is NIL.

Non-NIL messages notify registered sinks synchronously in registration order.
Clearing the stored message does not notify sinks. Sink callback errors propagate
and stop dispatch. Returns MINIBUFFER."
  (setf (%minibuffer-message minibuffer) text)
  (minibuffer-log-message text)
  minibuffer)

(defun minibuffer-log-message (text)
  "Notify registered message sinks without changing any minibuffer's echo.

NIL does not notify sinks. Callback order and error propagation match
MINIBUFFER-MESSAGE. Returns TEXT."
  (when text
    (dolist (sink
             (mapcar (lambda (entry) (cons (car entry) (cdr entry)))
                     *message-sinks*))
      (funcall (cdr sink) text)))
  text)
