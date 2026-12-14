(in-package #:loom/feature/completion)

(defstruct dabbrev-state buffer start end version candidates index)
(defvar *dabbrev-state* nil)

(defun %dabbrev-word-character-p (character)
  (or (alphanumericp character) (char= character #\_)))

(defun %dabbrev-words (text start end)
  (loop with words = nil
        with index = start
        while (< index end)
        do (if (%dabbrev-word-character-p (char text index))
               (let ((begin index))
                 (loop while (and (< index end)
                                  (%dabbrev-word-character-p (char text index)))
                       do (incf index))
                 (push (subseq text begin index) words))
               (incf index))
        finally (return (nreverse words))))

(defun %dabbrev-candidates (buffer start end prefix)
  (let* ((text (loom/core/buffer:buffer-text buffer))
         (before (%dabbrev-words text (loom/core/buffer:buffer-narrow-start-offset buffer) start))
         (after (%dabbrev-words text end (loom/core/buffer:buffer-narrow-end-offset buffer)))
         (others (loop for other in (loom/feature/buffers:registered-buffers
                                     loom/core/editor-session:*editor-session*)
                       unless (eq other buffer)
                       append (let ((other-text (loom/core/buffer:buffer-text other)))
                                (%dabbrev-words other-text
                                                (loom/core/buffer:buffer-narrow-start-offset other)
                                                (loom/core/buffer:buffer-narrow-end-offset other)))))
         (candidates nil))
    (dolist (word (append (reverse before) after others) (nreverse candidates))
      (when (and (> (length word) (length prefix))
                 (string= prefix word :end2 (length prefix))
                 (not (member word candidates :test #'string=)))
        (push word candidates)))))

(defun %dabbrev-replace (state candidate)
  (let* ((buffer (dabbrev-state-buffer state))
         (start (dabbrev-state-start state))
         (start-position (loom/core/buffer:buffer-offset-position buffer start))
         (end-position (loom/core/buffer:buffer-offset-position buffer (dabbrev-state-end state))))
    (loom/core/buffer:buffer-delete-region
     buffer (loom/core/buffer:buffer-position-line start-position)
     (loom/core/buffer:buffer-position-column start-position)
     (loom/core/buffer:buffer-position-line end-position)
     (loom/core/buffer:buffer-position-column end-position)
     :undo-replacement-p t)
    (loom/core/buffer:buffer-set-point-offset buffer start)
    (loom/core/buffer:buffer-insert-string buffer candidate)
    (setf (dabbrev-state-end state) (+ start (length candidate))
          (dabbrev-state-version state) (loom/core/buffer:buffer-version buffer))))

(defun dabbrev-expand ()
  "Expand the word before point using words from open buffers."
  (let* ((buffer (loom/core/window-tree:window-buffer
                  (loom/core/window-tree:window-tree-selected-window
                   (loom/core/editor-session:editor-state-window-tree
                    loom/core/editor-session:*editor-state*))))
         (point (loom/core/buffer:buffer-point-offset buffer))
         (repeat-p (and *dabbrev-state*
                        (equal (loom/core/command:previous-command-id) "dabbrev-expand")
                        (eq buffer (dabbrev-state-buffer *dabbrev-state*))
                        (= point (dabbrev-state-end *dabbrev-state*))
                        (= (loom/core/buffer:buffer-version buffer)
                           (dabbrev-state-version *dabbrev-state*)))))
    (unless repeat-p
      (let* ((text (loom/core/buffer:buffer-text buffer))
             (start (loop for index downfrom point above (loom/core/buffer:buffer-narrow-start-offset buffer)
                          while (%dabbrev-word-character-p (char text (1- index)))
                          finally (return index)))
             (prefix (subseq text start point))
             (candidates (and (< start point) (%dabbrev-candidates buffer start point prefix))))
        (setf *dabbrev-state*
              (and candidates (make-dabbrev-state :buffer buffer :start start :end point
                                                   :version (loom/core/buffer:buffer-version buffer)
                                                   :candidates candidates :index -1)))))
    (if *dabbrev-state*
        (let* ((state *dabbrev-state*)
               (index (mod (1+ (dabbrev-state-index state))
                           (length (dabbrev-state-candidates state)))))
          (setf (dabbrev-state-index state) index)
          (%dabbrev-replace state (nth index (dabbrev-state-candidates state))))
        (loom/core/minibuffer:minibuffer-message
         (loom/core/editor-session:editor-state-minibuffer
          loom/core/editor-session:*editor-state*) "No abbreviation found"))))

(loom/core/command:register-command-spec
 :feature/completion "dabbrev-expand" "dabbrev-expand" #'dabbrev-expand
 :keys '((:alt #\/)) :keymap :global :group "editing"
 :help "M-/ Expand abbreviation" :help-order 59
 :mutates t :prompts nil :needs-region nil :external nil :modes '(:all))
