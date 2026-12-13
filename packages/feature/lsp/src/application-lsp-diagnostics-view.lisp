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

(eval-when (:load-toplevel :execute)
  (loom/core/editor-session:register-mode-line-segment :diagnostics 60 (function %mode-line-diagnostics) :feature/lsp))

(defparameter *lsp-diagnostics-buffer-name*
  "*Loom-Diagnostics*")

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
    (format output "Diagnostics for ~A~%" (buffer-name buffer))
    (if diagnostics
        (dolist (diagnostic diagnostics)
          (write-line (%lsp-diagnostic-text-line diagnostic) output))
        (write-line "No diagnostics." output))))
