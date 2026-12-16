(in-package #:loom/test)

#+linux
(describe "LSP progress on Linux"
  (it "does not drain pending progress with the default deadline"
    (%with-initialized-fake-lsp-session ((transport session))
      (expect loom/feature/lsp::*lsp-progress-timeout-seconds* :to-equal 0)
      (%fake-push-and-drain transport session "{\"jsonrpc\":\"2.0\",\"id\":10,\"method\":\"window/workDoneProgress/create\",\"params\":{\"token\":1}}")
      (with-replaced-function
          (lsp-session-drain (lambda (current) (declare (ignore current)) (error "unexpected Linux progress drain")))
        (lsp-session-stop session :timeout 0))
      (expect (gethash "method" (%fake-sent-message transport 3)) :to-equal "shutdown"))))

(describe "LSP progress deadline"
  (it "does not drain created progress after the session deadline"
    (%with-initialized-fake-lsp-session ((transport session))
      (%fake-push-and-drain transport session "{\"jsonrpc\":\"2.0\",\"id\":10,\"method\":\"window/workDoneProgress/create\",\"params\":{\"token\":1}}")
      (setf (loom/feature/lsp::lsp-session-started-at session)
            (- (get-internal-real-time) (* 10 internal-time-units-per-second)))
      (with-replaced-function
          (lsp-session-drain (lambda (current) (declare (ignore current)) (error "unexpected drain after deadline")))
        (lsp-session-stop session :timeout 0))
      (expect (gethash "method" (%fake-sent-message transport 3)) :to-equal "shutdown"))))

(describe "LSP progress creation without params"
  (it "returns null without tracking a token"
    (%with-initialized-fake-lsp-session ((transport session))
      (%fake-push-and-drain transport session "{\"jsonrpc\":\"2.0\",\"id\":10,\"method\":\"window/workDoneProgress/create\"}")
      (expect (gethash "result" (%fake-sent-message transport 2)) :to-be json-kit:+json-null+)
      (expect (hash-table-count (loom/feature/lsp::lsp-session-pending-progress session)) :to-equal 0))))

(describe "LSP shutdown after EOF"
  (it "stops after one drain when a created progress loses its transport"
    (%with-initialized-fake-lsp-session ((transport session))
      (%fake-push-and-drain transport session "{\"jsonrpc\":\"2.0\",\"id\":10,\"method\":\"window/workDoneProgress/create\",\"params\":{\"token\":1}}")
      (let ((original (symbol-function (quote lsp-session-drain)))
            (drains 0)
            (loom/feature/lsp::*lsp-progress-timeout-seconds* 1.5))
        (unwind-protect
             (with-replaced-function
                 (loom/feature/lsp::%lsp-drain-message
                  (lambda (current) (declare (ignore current)) (error (quote loom/feature/lsp::lsp-transport-eof))))
               (with-replaced-function
                   (lsp-session-drain
                    (lambda (current)
                      (incf drains)
                      (when (> drains 1) (error "Repeated drain after EOF"))
                      (funcall original current)))
                 (lsp-session-stop session :timeout 0)
                 (expect drains :to-equal 1)
                 (expect (%fake-closed-p transport) :to-be t)))
          (clrhash (loom/feature/lsp::lsp-session-pending-progress session)))))))

(describe "LSP shutdown progress"
  (it "waits for all created progress before shutdown"
    (%with-initialized-fake-lsp-session ((transport session))
      (%fake-push-and-drain transport session "{\"jsonrpc\":\"2.0\",\"id\":10,\"method\":\"window/workDoneProgress/create\",\"params\":{\"token\":1}}")
      (%fake-push-and-drain transport session "{\"jsonrpc\":\"2.0\",\"id\":11,\"method\":\"window/workDoneProgress/create\",\"params\":{\"token\":\"two\"}}")
      (let ((original (symbol-function (quote lsp-session-drain)))
            (drains 0)
            (loom/feature/lsp::*lsp-progress-timeout-seconds* 1.5))
        (with-replaced-function
            (lsp-session-drain
             (lambda (current)
               (incf drains)
               (expect (loom/feature/lsp::lsp-session-pending-shutdown-id current) :to-be nil)
               (when (= drains 1)
                 (%fake-push-incoming transport "{\"jsonrpc\":\"2.0\",\"method\":\"$/progress\",\"params\":{\"token\":1,\"value\":{\"kind\":\"end\"}}}"))
               (when (= drains 2)
                 (%fake-push-incoming transport "{\"jsonrpc\":\"2.0\",\"method\":\"$/progress\",\"params\":{\"token\":\"two\",\"value\":{\"kind\":\"end\"}}}"))
               (funcall original current)))
          (lsp-session-stop session :timeout 0))
        (expect drains :to-equal 2)
        (expect (gethash "method" (%fake-sent-message transport 4)) :to-equal "shutdown"))))
  (it "sends shutdown after the progress timeout"
    (%with-initialized-fake-lsp-session ((transport session))
      (%fake-push-and-drain transport session "{\"jsonrpc\":\"2.0\",\"id\":10,\"method\":\"window/workDoneProgress/create\",\"params\":{\"token\":1}}")
      (let ((loom/feature/lsp::*lsp-progress-timeout-seconds* 1.5)
            (original (symbol-function (quote lsp-session-drain)))
            (drains 0))
        (with-replaced-function
            (lsp-session-drain (lambda (current) (incf drains) (funcall original current)))
          (lsp-session-stop session :timeout 0))
        (expect (>= drains 2) :to-be t))
      (expect (gethash "method" (%fake-sent-message transport 3)) :to-equal "shutdown")))
  (it "does not drain when no progress was created"
    (%with-initialized-fake-lsp-session ((transport session))
      (with-replaced-function
          (lsp-session-drain (lambda (current) (declare (ignore current)) (error "unexpected drain")))
        (lsp-session-stop session :timeout 0))
      (expect (gethash "method" (%fake-sent-message transport 2)) :to-equal "shutdown"))))

(describe
  "LSP session shutdown"
  (it "does not receive messages after the session is closed"
    (%with-started-fake-lsp-session ((transport session))
      (setf (loom/feature/lsp::lsp-session-closed-p session) t)
      (expect (lsp-session-drain session) :to-be session)
      (expect (%fake-sent-in-order transport) :to-have-length 1)))

  (it "rejects a negative shutdown timeout"
    (%with-fake-lsp-session ((transport session))
      (signals type-error
        (lsp-session-stop session :timeout -1))))

  (it "rejects a non-numeric shutdown timeout"
    (%with-fake-lsp-session ((transport session))
      (signals type-error
        (lsp-session-stop session :timeout :immediate))))

  (it "stops with shutdown followed by exit after an acknowledge"
    (%with-started-fake-lsp-session ((transport session))
      (%fake-push-initialize-response
       transport
       "{\"capabilities\":{\"hoverProvider\":true},\"serverInfo\":{\"name\":\"fake\",\"version\":\"1\"}}")
      (lsp-session-drain session)
      (%fake-push-incoming
       transport
       "{\"jsonrpc\":\"2.0\",\"id\":2,\"result\":null}")
      (lsp-session-stop session)
      (expect (%fake-closed-p transport) :to-be-truthy)
      (let* ((messages (%fake-sent-in-order transport))
             (shutdown (%fake-sent-message transport 2))
             (exit (%fake-sent-message transport 3)))
        (expect messages :to-have-length 4)
        (expect (gethash "method" shutdown)
                :to-equal "shutdown")
        (expect (gethash "id" shutdown)
                :to-equal 2)
        (expect (gethash "method" exit)
                :to-equal "exit"))))

  (it "falls back to exit when shutdown is not acknowledged"
    (%with-initialized-fake-lsp-session ((transport session))
      (lsp-session-stop session :timeout 0)
      (let* ((messages (%fake-sent-in-order transport))
             (shutdown (%fake-sent-message transport 2))
             (exit (%fake-sent-message transport 3)))
        (expect messages :to-have-length 4)
        (expect (gethash "method" shutdown)
                :to-equal "shutdown")
        (expect (gethash "method" exit)
                :to-equal "exit")
        (expect (lsp-session-last-error session) :to-be nil)
        (expect (%fake-closed-p transport) :to-be-truthy)))))
