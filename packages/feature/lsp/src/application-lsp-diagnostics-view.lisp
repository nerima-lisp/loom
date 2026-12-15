(in-package #:loom/feature/lsp)

(defun %mode-line-diagnostics (buffer state)
  (let* ((editor-session (and state (loom/core/editor-session:editor-state-session state)))
         (session (and editor-session (lsp-session-for-buffer editor-session buffer)))
         (diagnostics (and session (lsp-session-diagnostics session buffer))))
    (when diagnostics
      (let ((counts (list (cons "error" 0) (cons "warning" 0) (cons "info" 0) (cons "hint" 0))))
        (dolist (diagnostic diagnostics)
          (incf (cdr (assoc (lsp-diagnostic-severity-name (lsp-diagnostic-severity diagnostic)) counts :test (function string=)))))
        (with-output-to-string (output)
          (write-string "  Diag:" output)
          (dolist (entry counts)
            (when (plusp (cdr entry))
              (format output " ~A~D" (char (string-upcase (car entry)) 0) (cdr entry)))))))))
(progn
  (defun %mode-line-progress (buffer state)
    (declare (ignore buffer))
    (let* ((capabilities loom/feature/ui-report:*terminal-capabilities*)
           (editor-session (and state (loom/core/editor-session:editor-state-session state))))
      (when (and capabilities (loom/feature/ui-report:l1-enabled-p capabilities)
                 editor-session
                 (member :feature/lsp (loom/core/editor-session:editor-session-slice-names editor-session)))
        (let ((sessions (lsp-session-registry-state-sessions (%lsp-session-registry editor-session))))
          (loop for session being the hash-values of sessions
                unless (lsp-session-closed-p session)
                  do (loop for percent being the hash-values of (lsp-session-progress session)
                           do (return-from %mode-line-progress
                                (format nil " [~A]" (cl-tty-kit:format-progress-bar (/ percent 100) 10)))))))))
  (eval-when (:load-toplevel :execute)
    (loom/core/editor-session:register-mode-line-segment :feature/lsp :progress 55 (function %mode-line-progress))))
(defun lsp-buffer-diagnostics (editor-session buffer)
  "Return diagnostics associated with BUFFER without filesystem access."
  (when (and editor-session
             (member :feature/lsp (loom/core/editor-session:editor-session-slice-names editor-session)))
    (let ((sessions (lsp-session-registry-state-sessions (%lsp-session-registry editor-session)))
          (uri (%lsp-buffer-uri buffer))
          (fallback nil))
      (when uri
        (loop for session being the hash-values of sessions
              unless (lsp-session-closed-p session)
                do (let ((document (gethash uri (lsp-session-documents session)))
                         (diagnostics (gethash uri (lsp-session-diagnostic-table session))))
                     (when (and document (member buffer (lsp-document-buffers document) :test (function eq)))
                       (return-from lsp-buffer-diagnostics (copy-list diagnostics)))
                     (when (and (null document) diagnostics
                                (equal (lsp-session-language-id session)
                                       (%lsp-language-id (loom/core/buffer:buffer-major-mode buffer))))
                       (setf fallback diagnostics))))
        (copy-list fallback)))))
(progn
  (defun lsp-hover-display (editor-session)
    "Return the active hover display for EDITOR-SESSION."
    (when (and editor-session
               (member :feature/lsp (loom/core/editor-session:editor-session-slice-names editor-session)))
      (lsp-session-registry-state-hover (%lsp-session-registry editor-session))))
  (defun %lsp-dismiss-hover-on-key (editor-session event kind)
    (declare (ignore event kind))
    (when (member :feature/lsp (loom/core/editor-session:editor-session-slice-names editor-session))
      (let ((registry (%lsp-session-registry editor-session)))
        (incf (lsp-session-registry-state-input-serial registry))
        (setf (lsp-session-registry-state-hover registry) nil)))
    :pass)
  (eval-when (:load-toplevel :execute)
    (loom/core/editor-session:register-session-hook
     :key-input :feature/lsp (function %lsp-dismiss-hover-on-key))))

(eval-when (:load-toplevel :execute)
  (loom/core/editor-session:register-mode-line-segment :feature/lsp :diagnostics 60 (function %mode-line-diagnostics)))

(defparameter *lsp-diagnostics-buffer-name*
  "*Loom-Diagnostics*")

(defparameter +lsp-diagnostics-heading+ "Diagnostics for "
  "The text before the diagnosed buffer's name on the first line of the list.")

(defvar *lsp-diagnostics-source* nil
  "The buffer whose diagnostics the *Loom-Diagnostics* buffer last listed.")

(defun lsp-diagnostics-link-spans (buffer line text)
  "Return ((START END PATH)) when LINE of the *Loom-Diagnostics* BUFFER, whose
text is TEXT, names the file it lists; otherwise NIL. PATH is absolute."
  (let* ((source *lsp-diagnostics-source*)
         (path (and source (buffer-path source)))
         (heading-end (length +lsp-diagnostics-heading+)))
    (when (and path (zerop line)
               (string= (buffer-name buffer) *lsp-diagnostics-buffer-name*)
               (string= text (concatenate 'string +lsp-diagnostics-heading+
                                          (buffer-name source))))
      (list (list heading-end (length text)
                  (if (pathnamep path) (namestring path) path))))))

(defun %lsp-diagnostics-buffer ()
  "Return the registered buffer used to display LSP diagnostics."
  (or
   (find *lsp-diagnostics-buffer-name*
         (registered-buffers *editor-session*)
         :key
         #'buffer-name
         :test
         #'string=)
   (register-buffer *editor-session*
                    (make-buffer :name *lsp-diagnostics-buffer-name*))))

(defun %replace-buffer-text (buffer text)
  "Replace BUFFER's complete contents with TEXT and mark it saved."
  (let ((end (buffer-offset-position buffer (length (buffer-text buffer)))))
    (unless
        (and (zerop (buffer-position-line end))
             (zerop (buffer-position-column end)))
      (buffer-delete-region buffer
                            0
                            0
                            (buffer-position-line end)
                            (buffer-position-column end)))
    (buffer-insert-string buffer text)
    (buffer-mark-saved buffer)))

(defun %lsp-diagnostic-text-line (diagnostic)
  "Format DIAGNOSTIC for display, preserving embedded newlines."
  (let* ((range (lsp-diagnostic-range diagnostic))
         (start (lsp-range-start range))
         (severity (lsp-diagnostic-severity diagnostic))
         (source (lsp-diagnostic-source diagnostic)))
    (format nil
            "~D:~D ~A~@[ [~A]~]~@[ (~A)~]"
            (1+ (lsp-position-line start))
            (1+ (lsp-position-character start))
            (lsp-diagnostic-message diagnostic)
            (and severity (lsp-diagnostic-severity-name severity))
            source)))

(defun %lsp-diagnostics-text (buffer diagnostics)
  "Render DIAGNOSTICS for BUFFER as plain text suitable for a Loom buffer."
  (with-output-to-string (output)
    (format output "~A~A~%" +lsp-diagnostics-heading+ (buffer-name buffer))
    (if diagnostics
        (dolist (diagnostic diagnostics)
          (write-line (%lsp-diagnostic-text-line diagnostic) output))
        (write-line "No diagnostics." output))))
