(in-package #:loom/test)

(describe
 "keymap continuations"
 (it "reads inherited prefix bindings without changing dispatch state"
     (let* ((parent (loom/core/command:make-keymap))
            (child (loom/core/command:make-keymap :parent parent))
            (prefix (cons '(:control) #\x))
            (next (cons '(:control) #\f)))
       (loom/core/command:keymap-define-key parent (list prefix next) "forward-char")
       (let ((state (loom/core/command:make-keymap-state child)))
         (expect (loom/core/command:keymap-state-dispatch state prefix (lambda (&rest args) (declare (ignore args)))) :to-equal :pending)
         (expect (loom/core/command:keymap-continuations child (loom/core/command:keymap-state-sequence state))
                 :to-equal (list (cons (list next) "forward-char")))
         (expect (loom/core/command:keymap-state-sequence state) :to-equal (list prefix)))))
 (it "uses the local subtree in preference to its parent"
     (let* ((parent (loom/core/command:make-keymap))
            (child (loom/core/command:make-keymap :parent parent))
            (prefix (cons '(:control) #\x))
            (parent-key (cons '(:control) #\f))
            (local-key (cons '(:control) #\b)))
       (loom/core/command:keymap-define-key parent (list prefix parent-key) "forward-char")
       (loom/core/command:keymap-define-key child (list prefix local-key) "backward-char")
       (expect (loom/core/command:keymap-continuations child (list prefix))
               :to-equal (list (cons (list local-key) "backward-char")))))
 (it "returns copies of key descriptors"
     (let* ((map (loom/core/command:make-keymap))
            (prefix (cons '(:control) #\x))
            (next (cons '(:control) #\f)))
       (loom/core/command:keymap-define-key map (list prefix next) "forward-char")
       (let ((returned (loom/core/command:keymap-continuations map (list prefix))))
         (setf (cdr (first (caar returned))) #\z)
         (expect (loom/core/command:keymap-lookup map (list prefix next))
                 :to-equal "forward-char"))))
 (it
  "checks the 600ms hint deadline immediately before and at the boundary"
  (let* ((now 1000)
         (deadline (+ now (ceiling (* 3/5 internal-time-units-per-second)))))
    (expect (loom::%key-hint-deadline-expired-p deadline (1- deadline))
            :to-be nil)
    (expect (loom::%key-hint-deadline-expired-p deadline deadline)
            :to-be t)
    (expect (loom::%key-hint-deadline-expired-p nil deadline)
            :to-be nil))))
