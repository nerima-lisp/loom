(in-package #:loom)

(defstruct (%terminal-report-parser (:constructor %make-terminal-report-parser ()))
  (state :ground)
  (sequence (make-array 0 :element-type (quote (unsigned-byte 8))
                          :adjustable t :fill-pointer 0))
  (paste-p nil)
  ;; True from the moment the L1 probe sends its cursor position request until
  ;; the first CPR-shaped sequence arrives, however late. That reply has the
  ;; same bytes as Shift-F3, so only this one is discarded.
  (cpr-pending nil))

(defvar *terminal-report-parser* (%make-terminal-report-parser))
(defvar *probe-buffered-input* nil)
(defvar *probe-replay-active* nil)

(defun %mode-report-sequence-p (sequence)
  "True for a DECRPM report `ESC [ ? Pm ; Ps $ y'."
  (and (> (length sequence) 5)
       (= (aref sequence 2) 63)
       (= (aref sequence (- (length sequence) 2)) 36)
       (= (aref sequence (1- (length sequence))) 121)))

(defun %cursor-position-sequence-p (sequence)
  "True for a cursor position report `ESC [ row ; column R'."
  (and (> (length sequence) 5)
       (= (aref sequence (1- (length sequence))) 82)
       (let ((body (subseq sequence 2 (1- (length sequence)))))
         (and (= 1 (count 59 body))
              (every (lambda (byte) (or (= byte 59) (<= 48 byte 57))) body)
              (not (= (aref body 0) 59))
              (not (= (aref body (1- (length body))) 59))))))

(defun %filter-terminal-reports (octets &optional report-function)
  (if (and (eq (%terminal-report-parser-state *terminal-report-parser*) :ground) (not (find 27 octets))) octets (let* ((parser *terminal-report-parser*)
         (sequence (%terminal-report-parser-sequence parser))
         (output (make-array 0 :element-type (quote (unsigned-byte 8))
                               :adjustable t :fill-pointer 0)))
    (labels ((emit-sequence ()
               (loop for byte across sequence do (vector-push-extend byte output)))
             (reset-sequence ()
               (setf (fill-pointer sequence) 0
                     (%terminal-report-parser-state parser) :ground))
             (finish-report ()
               (when report-function (funcall report-function (copy-seq sequence)))
               (reset-sequence)))
      (loop for byte across octets
            do (case (%terminal-report-parser-state parser)
                 (:ground
                  (if (= byte 27)
                      (progn (vector-push-extend byte sequence)
                             (setf (%terminal-report-parser-state parser) :escape))
                      (vector-push-extend byte output)))
                 (:escape
                  (vector-push-extend byte sequence)
                  (cond ((= byte 27)
                         (vector-push-extend 27 output)
                         (setf (fill-pointer sequence) 1))
                        ((= byte 91) (setf (%terminal-report-parser-state parser) :csi))
                        ((and (not (%terminal-report-parser-paste-p parser))
                              (member byte (quote (93 95 80))))
                         (setf (%terminal-report-parser-state parser) :string))
                        (t (emit-sequence) (reset-sequence))))
                 (:csi
                  (vector-push-extend byte sequence)
                  (when (<= 64 byte 126)
                    (cond
                      ((and (not (%terminal-report-parser-paste-p parser))
                            (= byte 99) (> (length sequence) 2)
                            (= (aref sequence 2) 63))
                       (finish-report))
                      ((and (not (%terminal-report-parser-paste-p parser))
                            (%mode-report-sequence-p sequence))
                       (finish-report))
                      ((and (not (%terminal-report-parser-paste-p parser))
                            (%terminal-report-parser-cpr-pending parser)
                            (%cursor-position-sequence-p sequence))
                       (setf (%terminal-report-parser-cpr-pending parser) nil)
                       (finish-report))
                      (t
                       (when (equalp sequence #(27 91 50 48 48 126))
                         (setf (%terminal-report-parser-paste-p parser) t))
                       (when (equalp sequence #(27 91 50 48 49 126))
                         (setf (%terminal-report-parser-paste-p parser) nil))
                       (emit-sequence) (reset-sequence)))))
                 (:string
                  (when (< (length sequence) 1024) (vector-push-extend byte sequence))
                  (cond ((= byte 7) (finish-report))
                        ((= byte 27) (setf (%terminal-report-parser-state parser) :string-escape))))
                 (:string-escape
                  (when (< (length sequence) 1024) (vector-push-extend byte sequence))
                  (cond ((= byte 92) (finish-report))
                        ((/= byte 27) (setf (%terminal-report-parser-state parser) :string))))))
      output))))

(defun %drain-buffered-octets (buffer start-count input-stream)
  "Read the octets already waiting on INPUT-STREAM into BUFFER, filling it
from index START-COUNT onwards and stopping at (LENGTH BUFFER) octets or as
soon as LISTEN reports nothing more is buffered -- so this never blocks.
Returns the resulting octet count."
  (loop with
        count = start-count
        while (and (< count (length buffer)) (listen input-stream))
        do (let ((byte (read-byte input-stream nil nil)))
             (unless byte
               (loop-finish))
             (setf (aref buffer count) byte)
             (incf count))
        finally (return count)))

(defun %read-input-octets (buffer input-stream)
  "Read pending startup input or at least one octet from INPUT-STREAM."
  (if *probe-buffered-input*
      (let ((count (min (length buffer) (length *probe-buffered-input*))))
        (replace buffer *probe-buffered-input* :end2 count)
        (setf *probe-buffered-input* (when (< count (length *probe-buffered-input*))
                                       (subseq *probe-buffered-input* count))
              *probe-replay-active* t)
        count)
      (let ((first (read-byte input-stream nil nil)))
        (when first
          (setf (aref buffer 0) first
                *probe-replay-active* nil)
          (%drain-buffered-octets buffer 1 input-stream)))))

(defvar *input-dispatch-decoder* nil
  "Decoder of the chunk being dispatched; an evaluation monitor takes its pending input.")

(defvar *input-replay-queue* nil
  "Cons whose CAR holds (:EVENTS . events) and (:OCTETS . octets) items in input order.

Items arrive while an evaluation runs and are dispatched after the current events.")

(defvar *active-evaluation-interruption* nil
  "The running evaluation's interruption state, shared with signal handlers and
the input monitor thread. It is assigned, never rebound, so other threads see it.")

(defvar *evaluation-termination-signal* nil
  "Wake byte 1 (SIGTERM) or 2 (SIGHUP) received during an evaluation, or NIL.

This is kept apart from the interruption reason, which a later forced C-g
replaces, so the loop still terminates with the signal's status.")

(defstruct (%evaluation-interruption
            (:constructor %make-evaluation-interruption
                (&optional on-interrupt
                 &aux (thread sb-thread:*current-thread*)))
            (:copier nil))
  (scope nil)
  ;; The evaluating thread and the evaluator's function that records state at
  ;; the moment an interruption is delivered; see %REQUEST-EVALUATION-INTERRUPTION.
  (thread nil)
  (on-interrupt nil)
  (keyboard-requests 0)
  ;; NIL until the evaluation's end or the D20 watchdog claims the right to
  ;; finish the session; see %CLAIM-EVALUATION-EXIT.
  (exit-claim nil))

(defun %claim-evaluation-exit (state claimant)
  "Atomically record CLAIMANT as the one side that finishes the session after
STATE's evaluation; return true only for the first claimant."
  (null (sb-ext:compare-and-swap (%evaluation-interruption-exit-claim state)
                                 nil
                                 claimant)))

(defun %wait-for-watchdog-exit ()
  ;; The watchdog runs the shutdown and exit-status hooks and then calls
  ;; _exit; it needs nothing from this thread, so waiting cannot deadlock.
  (loop (sleep 1)))

(defun %settle-evaluation-exit (state &optional
                                      (wait-function
                                       (function %wait-for-watchdog-exit)))
  "Claim the session finish for the returning evaluation, or wait for the
watchdog that already claimed it, so the :SHUTDOWN hooks run only once."
  (unless (%claim-evaluation-exit state :evaluation)
    (funcall wait-function)))

(defun %enqueue-input-replay (kind payload)
  (setf (car *input-replay-queue*)
        (append (car *input-replay-queue*) (list (cons kind payload)))))

(defun %evaluation-termination-reason (byte)
  (if (eql byte 1) :sigterm :sighup))

(defun %evaluation-quit-event-p (event)
  (and (typep event 'cl-tty-kit:key-event)
       (string= "C-g" (cl-tty-kit:key-event->string event))))

(defun %request-evaluation-interruption (state &key reason force)
  "Request interruption of STATE's scope, first queueing its ON-INTERRUPT.

SB-THREAD:INTERRUPT-THREAD runs a thread's interruptions first in, first out
(SBCL code/target-thread.lisp: INTERRUPT-THREAD's docstring, %INTERRUPT-THREAD
appends, RUN-INTERRUPTION pops). cl-concurrent-kit delivers an accepted request
as another INTERRUPT-THREAD function that unwinds to the scope boundary, and it
signals OPERATION-INTERRUPTED only after that unwind (src/timeout.lisp
%CALL-WITH-INTERRUPTIBLE-SCOPE). Queueing ON-INTERRUPT before every request
therefore runs it on the evaluating thread before any cleanup the transfer
unwinds, including SBCL's compilation-unit summary. The request stays the
last operation, as signal handlers require."
  (let ((scope (%evaluation-interruption-scope state))
        (on-interrupt (%evaluation-interruption-on-interrupt state)))
    (when (and scope on-interrupt)
      (sb-thread:interrupt-thread (%evaluation-interruption-thread state)
                                  on-interrupt))
    (cl-concurrent-kit:request-interruption scope :reason reason :force force)))

(defun %request-evaluation-keyboard-interruption (state)
  "Request interruption for one C-g on the monitor thread; :CONSUME drops its bytes.

The first C-g is an ordinary request so evaluated cleanup runs. A later C-g, or
one after a termination signal's request, forces the transfer through blocked
or replacing cleanup."
  (sb-thread:barrier (:read))
  (let ((scope (%evaluation-interruption-scope state)))
    (when (and scope
               (%request-evaluation-interruption
                state
                :reason :keyboard
                :force (or (plusp (%evaluation-interruption-keyboard-requests state))
                           (not (null *evaluation-termination-signal*)))))
      (incf (%evaluation-interruption-keyboard-requests state))
      :consume)))

(defun %request-evaluation-signal-interruption (byte start-exit-watchdog)
  "Interrupt the running evaluation for wake BYTE 1 or 2.

Call this as the last operation of a signal handler: an accepted request can be
delivered as soon as interrupts are enabled again. START-EXIT-WATCHDOG receives
the state and BYTE when the first termination signal arrives."
  (let ((state *active-evaluation-interruption*))
    (when state
      (unless *evaluation-termination-signal*
        (setf *evaluation-termination-signal* byte)
        (sb-thread:barrier (:memory))
        (funcall start-exit-watchdog state byte))
      (%request-evaluation-interruption
       state
       :reason (%evaluation-termination-reason byte)
       :force t))))

(defun %call-in-evaluation-scope (state thunk)
  "Run THUNK in an interruptible scope outside the evaluator's error handlers."
  (handler-case
      (cl-concurrent-kit:with-interruptible-scope (scope)
        (setf (%evaluation-interruption-scope state) scope)
        (sb-thread:barrier (:memory))
        ;; A termination signal that arrived before the scope existed found no
        ;; scope to request, so it is honored here instead.
        (if *evaluation-termination-signal*
            (values :interrupted
                    (%evaluation-termination-reason *evaluation-termination-signal*))
            (values :completed (multiple-value-list (funcall thunk)))))
    (cl-concurrent-kit:operation-interrupted (condition)
      (values :interrupted
              (cl-concurrent-kit:operation-interrupted-reason condition)))))

(defun %drain-lisp-buffered-input (input-stream)
  "Return the octets INPUT-STREAM can deliver without blocking, including its buffer."
  (let ((buffer (make-array 4096 :element-type '(unsigned-byte 8)))
        (chunks nil))
    (loop for count = (%drain-buffered-octets buffer 0 input-stream)
          while (plusp count)
          do (push (subseq buffer 0 count) chunks)
          while (= count (length buffer)))
    (apply (function concatenate)
           '(vector (unsigned-byte 8))
           (nreverse chunks))))

(defun %call-with-monitored-evaluation (state fd input-stream thunk)
  (let ((decoder *input-dispatch-decoder*)
        (buffered (%drain-lisp-buffered-input input-stream))
        (parser *terminal-report-parser*)
        (lock (sb-thread:make-mutex :name "terminal report filter"))
        (stop nil)
        (worker nil)
        (worker-error nil)
        (pending (make-array 0 :element-type '(unsigned-byte 8)))
        (retained (make-array 0 :element-type '(unsigned-byte 8)))
        (reader nil)
        (writer nil))
    (when (plusp (length buffered))
      (%enqueue-input-replay :events
                             (cl-tty-kit:decode-input-chunk decoder (%filter-terminal-reports buffered))))
    (multiple-value-setq (reader writer) (sb-unix:unix-pipe))
    (unless reader (error "Unable to create terminal filter pipe: ~A" writer))
    (unwind-protect
         (progn
           (dolist (pipe-fd (list reader writer))
             (sb-posix:fcntl pipe-fd sb-posix:f-setfl
                             (logior (sb-posix:fcntl pipe-fd sb-posix:f-getfl)
                                     sb-posix:o-nonblock))
             (sb-posix:fcntl pipe-fd sb-posix:f-setfd
                             (logior (sb-posix:fcntl pipe-fd sb-posix:f-getfd) 1)))
           (setf worker
                 (sb-thread:make-thread
                  (lambda ()
                    (let ((*terminal-report-parser* parser)
                          (buffer (make-array 4096 :element-type '(unsigned-byte 8))))
                      (handler-case
                          (loop until (sb-thread:with-mutex (lock) stop)
                                do (if (plusp (length pending))
                                       (let ((written (cl-tty-kit:fd-write-octets writer (coerce pending (quote (simple-array (unsigned-byte 8) (*)))))))
                                         (setf pending (subseq pending written))
                                         (when (zerop written) (sleep 0.001)))
                                       (when (cl-tty-kit:fd-wait fd :input 0.005)
                                         (let ((count (cl-tty-kit:fd-read-octets fd buffer)))
                                           (when (eql count 0) (return))
                                           (when count
                                             (setf pending (%filter-terminal-reports
                                                            (subseq buffer 0 count))))))))
                        (serious-condition (condition) (setf worker-error condition)))))
                  :name "terminal report filter"))
           (multiple-value-bind (ignored body-values)
               (cl-tty-kit:call-with-input-monitor
                reader
                (lambda () (%call-in-evaluation-scope state thunk))
                (lambda (event)
                  (when (%evaluation-quit-event-p event)
                    (%request-evaluation-keyboard-interruption state)))
                :decoder decoder
                :on-finish (lambda (octets) (setf retained octets)))
             (declare (ignore ignored))
             (values-list body-values)))
      (sb-thread:with-mutex (lock) (setf stop t))
      (when worker (sb-thread:join-thread worker))
      (let ((buffer (make-array 4096 :element-type '(unsigned-byte 8)))
            (chunks (list retained)))
        (loop for count = (cl-tty-kit:fd-read-octets reader buffer)
              while (and count (plusp count))
              do (push (subseq buffer 0 count) chunks))
        (push pending chunks)
        (%enqueue-input-replay :octets
                               (apply (function concatenate)
                                      '(vector (unsigned-byte 8))
                                      (nreverse chunks))))
      (sb-posix:close reader)
      (sb-posix:close writer)
      (when worker-error (error worker-error)))))

(defun %call-with-evaluation-interruption (fd input-stream thunk
                                           &optional on-interrupt)
  "Evaluate THUNK interruptibly, monitoring FD for C-g during input dispatch.

Return :COMPLETED and THUNK's values as a list, or :INTERRUPTED and the reason.
ON-INTERRUPT runs on this thread when an interruption is delivered, before the
unwind. A nested evaluation runs inside the outer one's scope and monitor."
  (if *active-evaluation-interruption*
      (values :completed (multiple-value-list (funcall thunk)))
      (let ((state (%make-evaluation-interruption on-interrupt)))
        (unwind-protect
            (progn
              (setf *active-evaluation-interruption* state)
              (sb-thread:barrier (:memory))
              (if (and fd *input-dispatch-decoder* *input-replay-queue*)
                  (%call-with-monitored-evaluation state fd input-stream thunk)
                  (%call-in-evaluation-scope state thunk)))
          (%settle-evaluation-exit state)
          (setf *active-evaluation-interruption* nil)))))

(defun %dispatch-input-events (events keymap-state)
  "Route decoded key and mouse EVENTS until a termination signal is pending."
  (let ((session (editor-state-session *editor-state*)))
    (dolist (event events)
      (when *evaluation-termination-signal*
        (return))
      (cond
        ((typep event 'cl-tty-kit:mouse-event)
         (handler-case
             (loom/core/editor-session:run-session-hooks
              :input-event
              session
              :mouse
              event)
           (error (condition)
             (minibuffer-message (editor-state-minibuffer *editor-state*)
                                 (princ-to-string condition)))))
        ((typep event 'cl-tty-kit:key-event)
         (let ((event-type (cl-tty-kit:key-event-type event)))
           (if (member event-type (quote (:character :special)) :test (function eq))
               (%dispatch-key-event event keymap-state)
               (handler-case
                   (let ((result
                           (loom/core/editor-session:run-session-hooks
                            :input-event
                            session
                            event-type
                            (if (eq event-type :paste)
                                (or (cl-tty-kit:key-event-text event)
                                    (cl-tty-kit:key-event-code event))
                                (cl-tty-kit:key-event-code event)))))
                     (when (eq result :pass)
                       (%dispatch-key-event event keymap-state nil)))
                 (error (condition)
                   (minibuffer-message (editor-state-minibuffer *editor-state*)
                                       (princ-to-string condition)))))))
        (t
         (let ((logger
                 (log-kit:make-logger
                  :name "loom.input"
                  :handler (log-kit:make-text-handler :stream *error-output*)
                  :level log-kit:+level-warn+)))
           (log-kit:log-warn logger
                             "Discarding unsupported input event"
                             :event-type (type-of event))))))))

(defun %dispatch-input-chunk (decoder buffer count keymap-state)
  "Decode octets and route key and mouse events.

Input read while an evaluation ran is dispatched after the chunk's own events,
in arrival order, through the same DECODER."
  (let* ((chunk
           (if (= count (length buffer))
               buffer
               (subseq buffer 0 count)))
         (*input-dispatch-decoder* decoder)
         (*input-replay-queue* (list nil)))
    (%dispatch-input-events (cl-tty-kit:decode-input-chunk decoder (if *probe-replay-active*
                                                       (prog1 chunk (setf *probe-replay-active* nil))
                                                       (%filter-terminal-reports chunk)))
                            keymap-state)
    (loop for item = (pop (car *input-replay-queue*))
          while (and item (not *evaluation-termination-signal*))
          do (%dispatch-input-events
              (if (eq (car item) :events)
                  (cdr item)
                  (cl-tty-kit:decode-input-chunk decoder (cdr item)))
              keymap-state))))
