(in-package #:loom/feature/syntax-highlighting)

(defstruct (%syntax-line-entry (:constructor %make-syntax-line-entry))
  text
  (start-state :code)
  (end-state :code)
  start-stack end-stack events
  token-source
  (token-offset 0)
  tokens)

(defstruct (syntax-line-cache
            (:constructor make-syntax-line-cache (mode version))
            (:copier nil))
  "Reader states of one buffer's absolute lines for MODE, valid at VERSION."
  mode
  version
  (valid-through -1)
  (lines (make-array 0 :adjustable t :fill-pointer 0)))

(defun syntax-line-cache-invalidate (cache changed-line version)
  "Mark CACHE's states from CHANGED-LINE onward for revalidation at VERSION."
  (setf (syntax-line-cache-valid-through cache)
        (min (syntax-line-cache-valid-through cache) (1- changed-line))
        (syntax-line-cache-version cache) version)
  cache)

(progn
(defun %syntax-form-name (tokens position)
  (let ((words nil))
    (dolist (token tokens)
      (let ((kind (syntax-token-kind token))
            (text (syntax-token-text token)))
        (incf position (length text))
        (unless (member kind (quote (:whitespace :comment)))
          (unless (member kind (quote (:plain :keyword))) (return))
          (push (cons text position) words)
          (when (= (length words) 2) (return)))))
    (setf words (nreverse words))
    (when words
      (if (and (second words) (member (caar words) (quote ("defun" "defmacro" "defmethod" "defclass" "defstruct")) :test (function string-equal)))
          (values (format nil "~A ~A" (caar words) (caadr words)) (cdadr words))
          (values (caar words) (cdar words))))))
(defun %syntax-structure (tokens line initial-stack)
  (let ((stack initial-stack) (depth (length initial-stack)) (events nil) (position 0) (colored nil)
        (kinds (quote (:paren-1 :paren-2 :paren-3 :paren-4 :paren-5 :paren-6))))
    (loop for remaining on tokens for token = (first remaining) for text = (syntax-token-text token)
          do (when (and (eq (syntax-token-kind token) :delimiter) (= (length text) 1))
               (case (char text 0)
                 (#\( (setf token (%make-syntax-token (nth (mod depth 6) kinds) text))
                       (multiple-value-bind (name name-end) (%syntax-form-name (rest remaining) (1+ position))
                         (push (list line position name name-end) stack))
                       (incf depth) (push (cons (1+ position) stack) events))
                 (#\) (when stack (decf depth)
                         (setf token (%make-syntax-token (nth (mod depth 6) kinds) text) stack (rest stack))
                         (push (cons (1+ position) stack) events)))))
             (push token colored) (incf position (length text)))
    (values (nreverse colored) stack (nreverse events))))
(defun %syntax-cache-state-through (buffer cache absolute-line)
  (let ((lines (syntax-line-cache-lines cache)))
    (loop for line from (1+ (syntax-line-cache-valid-through cache)) to absolute-line
          for text = (buffer-line buffer line)
          for previous = (when (plusp line) (aref lines (1- line)))
          for state = (if previous (%syntax-line-entry-end-state previous) :code)
          for stack = (when previous (%syntax-line-entry-end-stack previous))
          for old = (when (< line (length lines)) (aref lines line))
          do (unless (and old (eql state (%syntax-line-entry-start-state old))
                          (equal stack (%syntax-line-entry-start-stack old))
                          (string= text (%syntax-line-entry-text old)))
               (multiple-value-bind (tokens end-state) (%syntax-scan-line text state t)
                 (multiple-value-bind (colored end-stack events) (%syntax-structure tokens line stack)
                   (declare (ignore colored))
                   (setf old (%make-syntax-line-entry :text text :start-state state :end-state end-state
                              :start-stack stack :end-stack end-stack :events events)))))
             ;; A converged line reuses its old state and tokens. Later directly
             ;; edited lines still need validation when they enter a viewport.
             (if (< line (length lines)) (setf (aref lines line) old) (vector-push-extend old lines))
             (setf (syntax-line-cache-valid-through cache) line))
    (aref lines absolute-line)))
(defun syntax-cached-forms-at (cache buffer line column)
  (let* ((entry (%syntax-cache-state-through buffer cache line))
         (stack (%syntax-line-entry-start-stack entry)))
    (dolist (event (%syntax-line-entry-events entry))
      (when (> (car event) column) (return))
      (setf stack (cdr event)))
    stack)))

(defun %syntax-trim-token-prefix (tokens offset)
  (loop while (and tokens (>= offset (length (syntax-token-text (first tokens)))))
        do (decf offset (length (syntax-token-text (pop tokens)))))
  (if (and tokens (plusp offset))
      (cons (%make-syntax-token (syntax-token-kind (first tokens))
                                (subseq (syntax-token-text (first tokens)) offset))
            (rest tokens))
      tokens))

(defun syntax-cached-line-tokens (cache buffer absolute-line text &optional (offset 0))
  "Return tokens for TEXT, displayed from character OFFSET of BUFFER absolute line.
CACHE must be current for BUFFER."
  (let ((mode (or (major-mode-from-name (syntax-line-cache-mode cache)) :fundamental)))
    (unless (eq mode :common-lisp)
      (return-from syntax-cached-line-tokens
        (syntax-highlight-line-for-mode text mode)))
    (let ((entry (%syntax-cache-state-through buffer cache absolute-line)))
      (unless (and (%syntax-line-entry-token-source entry)
                   (= offset (%syntax-line-entry-token-offset entry))
                   (string= text (%syntax-line-entry-token-source entry)))
        ;; Lex the hidden prefix of this displayed line together with its visible
        ;; suffix, so narrowing inside an escape or character literal stays exact.
        (let ((source (if (zerop offset) text
                          (concatenate 'string
                                       (subseq (%syntax-line-entry-text entry) 0 offset)
                                       text))))
          (setf (%syntax-line-entry-tokens entry)
                (%syntax-trim-token-prefix
                 (%syntax-structure (syntax-highlight-line source (%syntax-line-entry-start-state entry)) absolute-line (%syntax-line-entry-start-stack entry))
                 offset)
                (%syntax-line-entry-token-source entry) text
                (%syntax-line-entry-token-offset entry) offset)))
      (%syntax-line-entry-tokens entry))))
