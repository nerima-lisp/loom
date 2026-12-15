(in-package #:loom/feature/lsp)

(defgeneric lsp-transport-send (transport json)
  (:documentation "Send one JSON message over an LSP transport."))
(define-condition lsp-transport-send-exit-error (error)
  ((exit-status :initarg :exit-status
                :reader lsp-transport-send-exit-status))
  (:report (lambda (condition stream)
             (format stream
                     "LSP transport write failed after server exited with status ~D"
                     (lsp-transport-send-exit-status condition)))))

(defgeneric lsp-transport-receive (transport)
  (:documentation "Return one received JSON message without blocking, or NIL."))

(defgeneric lsp-transport-close (transport)
  (:documentation "Close an LSP transport and release its resources."))

(defstruct (lsp-process
            (:constructor
                %make-lsp-process
                (process input output error-output executor result-channel)))
  process
  input
  output
  error-output
  executor
  result-channel
  (exit-code nil)
  (closed-p nil))

(defun %lsp-process-readers (process channel)
  (list (lambda () (%lsp-process-read-output process channel))
        (lambda () (%lsp-process-drain-errors process))))

(defun %start-lsp-process-readers (process executor channel)
  (dolist (reader (%lsp-process-readers process channel))
    (multiple-value-bind (promise accepted)
        (cl-concurrent-kit:try-submit executor reader)
      (declare (ignore promise))
      (unless accepted (error "Could not start the LSP process reader"))))
  process)

(defun %close-lsp-resources (info input output error-output executor channel)
  (ignore-errors (close input))
  (when info
    (ignore-errors (uiop:terminate-process info :urgent t)))
  (ignore-errors (close output))
  (ignore-errors (close error-output))
  (when channel
    (ignore-errors (cl-concurrent-kit:close-channel channel)))
  (unwind-protect
       (when executor
         (ignore-errors
           (cl-concurrent-kit:shutdown-executor
            executor
            :wait t
            :cancel-pending t
            :timeout (cl-date-kit:duration-of-millis 100))))
    (when channel
      (ignore-errors (cl-concurrent-kit:close-channel channel)))))

(defun %cleanup-lsp-launch (info executor channel)
  (%close-lsp-resources
   info
   (when info (uiop:process-info-input info))
   (when info (uiop:process-info-output info))
   (when info (uiop:process-info-error-output info))
   executor
   channel))

(defun %launch-lsp-process (command directory)
  (let* ((info (uiop:launch-program
                command :shell nil :directory directory
                :input :stream :output :stream :error-output :stream
                :element-type '(unsigned-byte 8)))
         (channel (cl-concurrent-kit:make-channel :buffer-size 128))
         (executor (cl-concurrent-kit:make-executor
                    :size 2 :name "loom lsp process" :queue-capacity 2))
         (process (%make-lsp-process
                   info
                   (uiop:process-info-input info)
                   (uiop:process-info-output info)
                   (uiop:process-info-error-output info)
                   executor
                   channel)))
    (values process info executor channel)))

(defun make-lsp-process (command &key directory)
  "COMMAND is an argv list passed directly to UIOP, without a shell."
  (let ((info nil)
        (process nil)
        (channel nil)
        (executor nil))
    (handler-case
        (progn
          (multiple-value-setq (process info executor channel)
            (%launch-lsp-process command directory))
          (%start-lsp-process-readers process executor channel))
      (error (condition)
        (when process
          (lsp-transport-close process))
        (when (and info (null process))
          (%cleanup-lsp-launch info executor channel))
        (error condition)))))

(defmethod lsp-transport-send ((transport lsp-process) json)
  (when (lsp-process-closed-p transport)
    (error "LSP process transport is closed"))
  (handler-case
      (progn
        (write-sequence (loom-lsp-frame-encode json)
                        (lsp-process-input transport))
        (finish-output (lsp-process-input transport))
        json)
    (error (condition)
      (let ((exit-status (%lsp-process-exit-status transport)))
        (if (integerp exit-status)
            (error 'lsp-transport-send-exit-error
                   :exit-status exit-status)
            (error condition))))))

(progn
  (define-condition lsp-transport-eof (error) ()
    (:report (lambda (condition stream)
               (declare (ignore condition))
               (write-string "LSP server process output reached EOF" stream))))
  (defmethod lsp-transport-receive ((transport lsp-process))
  (unless (lsp-process-closed-p transport)
    (multiple-value-bind (result ready closed)
        (cl-concurrent-kit:try-recv (lsp-process-result-channel transport))
      (cond
        ((and ready result) result)
        ((or ready closed)
         (error 'lsp-transport-eof))
        (t nil))))))

(defmethod lsp-transport-close ((transport lsp-process))
  (unless (lsp-process-closed-p transport)
    (setf (lsp-process-closed-p transport) t)
    (%close-lsp-resources
     (lsp-process-process transport)
     (lsp-process-input transport)
     (lsp-process-output transport)
     (lsp-process-error-output transport)
     (lsp-process-executor transport)
     (lsp-process-result-channel transport)))
  transport)
