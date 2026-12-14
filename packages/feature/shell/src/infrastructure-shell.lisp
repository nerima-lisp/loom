(in-package #:loom/feature/shell)

(defun %shell-directory-pathname (directory)
  (let* ((pathname (pathname (or directory (uiop:getcwd))))
         (directory-pathname
           (if (and (stringp directory)
                    (not (uiop:directory-pathname-p pathname)))
               (uiop:ensure-directory-pathname pathname)
               (if (pathname-name pathname)
                   (make-pathname :name nil :type nil :version nil
                                  :defaults pathname)
                   pathname))))
    (truename directory-pathname)))

(defparameter *shell-command-timeout-seconds* 30
  "Maximum time allowed for one shell command invocation.")

(defun %shell-command-result (command working-directory timeout-seconds
                              process-result)
  (let* ((timed-out-p
           (process-kit:process-result-timed-out-p process-result))
         (signal (process-kit:process-result-signal process-result)))
    (make-shell-command-result
     :command command
     :directory (namestring working-directory)
     :output (or (process-kit:process-result-stdout process-result) "")
     :error-output
     (if timed-out-p
         (concatenate 'string
                      (or (process-kit:process-result-stderr process-result) "")
                      (format nil "Command timed out after ~,3F seconds.~%"
                              timeout-seconds))
         (or (process-kit:process-result-stderr process-result) ""))
     :exit-code
     (cond (timed-out-p 124)
           (signal (+ 128 signal))
           (t (process-kit:process-result-exit-code process-result))))))

(defun %write-shell-input-octets (fd octets offset) (sb-posix:write
                                                    fd
                                                    (sb-sys:sap+ (sb-sys:vector-sap octets) offset)
                                                    (- (length octets) offset)))

(defun %run-shell-process (command working-directory input timeout-seconds)
  (if (null input)
      (process-kit:run-shell command :directory working-directory
                             :output :capture :error :capture
                             :timeout timeout-seconds :on-timeout :return)
      (process-kit:with-process
          (process (process-kit:spawn "/bin/sh" (list "-c" command)
                                      :directory working-directory
                                      :environment (copy-list (sb-ext:posix-environ))
                                      :input :stream :output :stream :error :stream))
        (let* ((octets (sb-ext:string-to-octets input :external-format :default))
               (fd (sb-posix:dup (sb-sys:fd-stream-fd
                                  (process-kit:process-stdin process))))
               (stop-p nil)
               (feeder nil))
          (unwind-protect
               (progn
                 (sb-posix:fcntl fd sb-posix:f-setfl
                                 (logior (sb-posix:fcntl fd sb-posix:f-getfl 0)
                                         sb-posix:o-nonblock))
                 (setf feeder
                       (sb-thread:make-thread
                        (lambda ()
                          (unwind-protect
                              (handler-case
                              (sb-sys:with-pinned-objects (octets)
                                (loop with offset = 0
                                      while (and (< offset (length octets)) (not stop-p))
                                      do (handler-case
                                             (incf offset
                                                   (%write-shell-input-octets fd octets offset))
                                           (sb-posix:syscall-error (condition)
                                             (cond
                                               ((= (sb-posix:syscall-errno condition) sb-posix:epipe)
                                                (return))
                                               ((= (sb-posix:syscall-errno condition) sb-posix:eagain)
                                                (sleep 0.01))
                                               (t (error condition)))))))
                            (error (condition) condition))
                            (sb-posix:close fd)))))
                 (let ((result (process-kit:communicate process
                                                        :timeout timeout-seconds
                                                        :on-timeout :return)))
                   (setf stop-p t)
                   (let ((failure (sb-thread:join-thread feeder)))
                     (setf feeder nil fd nil)
                     (when failure
                       (error 'process-kit:process-io-error
                              :stream :stdin :cause failure)))
                   result))
            (setf stop-p t)
            (if feeder
                (sb-thread:join-thread feeder)
                (when fd (sb-posix:close fd))))))))

(defun run-shell-command (command &key directory
                                         (input nil input-supplied-p)
                                         (timeout-seconds
                                           *shell-command-timeout-seconds*))
  "Run COMMAND in DIRECTORY and capture both process streams.

COMMAND is intentionally passed through the platform shell, matching the
editor's pipe-command semantics.  A non-zero exit status is returned as data
in the result rather than signaled as a condition.

When INPUT-SUPPLIED-P is true, send INPUT to the process standard input and
close it after the string has been consumed.

TIMEOUT-SECONDS bounds the complete process invocation. A timed-out command
is represented as exit code 124 so callers can handle it as data."
  (check-type command string)
  (check-type timeout-seconds (real 0))
  (when input-supplied-p
    (check-type input string))
  (let ((working-directory (%shell-directory-pathname directory)))
    (labels ((execute (input-stream)
               (%shell-command-result
                command working-directory timeout-seconds
                (%run-shell-process command working-directory input-stream
                                    timeout-seconds))))
      (if input-supplied-p
          (execute input)
          (execute nil)))))
