(in-package #:loom/feature/lsp)

(defun %lsp-client-capabilities ()
  (json-kit:make-json-object
   (list
    (cons "workspace"
          (json-kit:make-json-object
           (list (cons "workspaceFolders" t))))
    (cons "window" (json-kit:make-json-object (list (cons "workDoneProgress" t))))
    (cons "textDocument"
          (json-kit:make-json-object
           (list
            (cons "synchronization"
                  (json-kit:make-json-object
                   (list (cons "dynamicRegistration" json-kit:+json-false+))))
            (cons "formatting"
                  (json-kit:make-json-object
                   (list (cons "dynamicRegistration" json-kit:+json-false+))))
            (cons "publishDiagnostics"
                  (json-kit:make-json-object
                   (list (cons "relatedInformation" t))))))))))

(defun %lsp-client-info ()
  (json-kit:make-json-object
   (list (cons "name" "Loom")
         (cons "version" (%client-version)))))

(defun %lsp-workspace-folders (root-uri)
  (when root-uri
    (list
     (json-kit:make-json-object
      (list (cons "uri" root-uri)
            (cons "name" "Loom workspace"))))))

(defun %lsp-initialize-params (session)
  (let ((root-uri (lsp-session-root-uri session)))
    (json-kit:make-json-object
     (append
      (list (cons "processId" json-kit:+json-null+)
            (cons "clientInfo" (%lsp-client-info))
            (cons "rootUri" (or root-uri json-kit:+json-null+))
            (cons "capabilities" (%lsp-client-capabilities)))
      (when root-uri
        (list (cons "workspaceFolders"
                    (%lsp-workspace-folders root-uri))))))))
