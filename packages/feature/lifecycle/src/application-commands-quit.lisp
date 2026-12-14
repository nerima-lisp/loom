(in-package #:loom/feature/lifecycle)

(define-condition loom-quit (condition) ()
  (:documentation
   "Signaled by SAVE-BUFFERS-KILL-TERMINAL to ask the main event loop in
src/application/event-loop.lisp to exit cleanly."))
(define-condition loom-quit-abort (condition) ()
  (:documentation
   "Signaled by KILL-LOOM-ABORT to request exit status 1 after modified buffers have been resolved."))

(progn
  (cl-prolog-kit:define-rulebase *quit-answer-rulebase*
    ((quit-action ?answer ?has-path :save-and-continue)
     (:when (and ?has-path (string-equal ?answer "s"))))
    ((quit-action ?answer ?has-path :discard-and-continue)
     (:when (string-equal ?answer "d")))
    ((quit-action ?answer ?has-path :cancel)
     (:when (string-equal ?answer "c"))))

  (defun %quit-answer-action (answer has-path-p)
    "Return the action ANSWER selects for the quit prompt %CONTINUE-QUIT
shows for one modified buffer: :SAVE-AND-CONTINUE, :DISCARD-AND-CONTINUE,
:CANCEL, or :RETRY (an unrecognized answer). HAS-PATH-P is false for a
buffer with no path, whose prompt offers only discard and cancel, so an
s answer there falls through to :RETRY as an unrecognized answer."
    (or (cl-prolog-kit:with-prolog-query (?action)
            (*quit-answer-rulebase* `(quit-action ,answer ,has-path-p ?action))
          ?action)
        :retry))

  (defun %quit-prompt-text (buffer)
    "Return the confirmation prompt for modified BUFFER."
    (loom/feature/buffers:confirmation-spec :feature/lifecycle (if (buffer-path buffer) :save :discard) (buffer-name buffer)))

  (defun %continue-quit-prompt (buffers buffer next)
    "Activate the quit prompt for BUFFER and continue with NEXT.
NEXT receives the remaining buffer list after a save or discard, or the
original list when the answer is invalid."
    (let* ((has-path-p (and (buffer-path buffer) t))
           (minibuffer (editor-state-minibuffer *editor-state*)))
      (multiple-value-bind (prompt tier keys) (%quit-prompt-text buffer)
        (minibuffer-activate
         minibuffer prompt
         :input-kind (when (< tier 3) :char)
         :allowed-characters keys
         :default-character (when (= tier 1) (char keys 0))
         :on-confirm
         (lambda (answer)
           (ecase (%quit-answer-action answer has-path-p)
             (:save-and-continue
              (buffer-save buffer)
              (funcall next (remove buffer buffers :count 1 :test (function eq))))
             (:discard-and-continue
              (funcall next (remove buffer buffers :count 1 :test (function eq))))
             (:cancel nil)
             (:retry (funcall next buffers))))
         :on-cancel
         (lambda () (minibuffer-message minibuffer "Quit"))))))

  (defun %continue-quit (buffers &optional (quit-condition (quote loom-quit)))
    "Prompt for the next modified buffer in BUFFERS, or signal QUIT-CONDITION."
    (let ((buffer (find-if (function buffer-modified-p) buffers)))
      (if buffer
          (%continue-quit-prompt
           buffers
           buffer
           (lambda (next-buffers)
             (%continue-quit next-buffers quit-condition)))
          (signal quit-condition))))

  (defun save-buffers-kill-terminal ()
    "Exit after resolving all modified buffers in the session."
    (%continue-quit (loom/feature/buffers:quit-buffer-list)))
  (progn
    (defun kill-loom-abort ()
      "Abort with exit status 1 after resolving modified buffers."
      (%continue-quit
       (loom/feature/buffers:quit-buffer-list)
       (quote loom-quit-abort)))

    (defun suspend-frame ()
      "Request suspension of the current text terminal frame."
      (loom/core/editor-session:request-terminal-suspend
       (loom/core/editor-session:editor-state-session *editor-state*)))

    (defun %lifecycle-signal-hook (session signal-name)
      (declare (ignore session))
      (if (member signal-name (quote (:term :hup)) :test (function eq))
          :terminate
          :continue))

    (defun %save-recovery-buffer-or-log (buffer reason index)
      ;; One buffer's failure goes to *Messages* through the lifecycle queue,
      ;; which any thread may use, and the remaining buffers are still written.
      (handler-case
          (when (buffer-modified-p buffer)
            (%save-recovery-buffer buffer reason index))
        (error (condition)
          (%log-lifecycle-message
           (format nil "Cannot write recovery files for ~A: ~A"
                   (buffer-name buffer) condition)))))

    (defun %lifecycle-shutdown-hook (session reason)
      ;; The evaluation watchdog runs this on its own thread, which does not see
      ;; the main thread's dynamic binding of *EDITOR-SESSION*.
      (unwind-protect
           (when
               (and
                *editor-state*
                (eq session
                    (loom/core/editor-session:editor-state-session *editor-state*))
                (member reason (quote (:sigterm :sighup)) :test (function eq)))
             (let ((loom/core/editor-session:*editor-session* session))
               (loop for buffer in (loom/feature/buffers:quit-buffer-list)
                     for index from 0
                     do (%save-recovery-buffer-or-log buffer reason index))))
        ;; Locks go last so a signal's recovery files exist before another loom
        ;; can take the file.
        (release-all-file-locks))
      nil)

    (eval-when (:load-toplevel :execute)
      (loom/core/editor-session:register-session-hook
       :signal
       :feature/lifecycle
       (function %lifecycle-signal-hook))
      (loom/core/editor-session:register-session-hook
       :shutdown
       :feature/lifecycle
       (function %lifecycle-shutdown-hook)))))
