(defpackage #:loom/feature/minibuffer-ui
  (:use #:cl)
  (:import-from #:loom/core/editor-session
                #:*editor-state*
                #:editor-state-minibuffer
                #:editor-state-session
                #:frame-snapshot-height
                #:frame-snapshot-width
                #:make-render-operation
                #:register-session-hook)
  (:import-from #:loom/core/minibuffer
                #:minibuffer-active-p
                #:minibuffer-completion-candidates))
(in-package #:loom/feature/minibuffer-ui)
(defun %minibuffer-completion-render-operations (session snapshot)
  "Draw the active minibuffer's completion candidates."
  (let* ((state *editor-state*)
         (minibuffer (when (and state (eq (editor-state-session state) session))
                       (editor-state-minibuffer state)))
         (width (frame-snapshot-width snapshot))
         (height (frame-snapshot-height snapshot)))
    (when (and minibuffer (minibuffer-active-p minibuffer))
      (let* ((candidates (minibuffer-completion-candidates minibuffer))
             (count (length candidates))
             (index (loom/core/minibuffer:minibuffer-completion-index minibuffer))
             (prompt (or (loom/core/minibuffer:minibuffer-prompt-string minibuffer) "")))
        (cond
          ((and (string= prompt "M-x ") (>= width 6) (>= height 4))
           (%palette-operations minibuffer candidates width height))
          ((and (plusp count) (> height 2))
           (multiple-value-bind (first visible more)
               (%completion-window count index (min 6 (- height 2)))
             (let* ((rows (+ visible (if more 1 0)))
                    (counter (format nil "~D/~D" (1+ index) count)))
               (append
                (%candidate-list-operations minibuffer candidates 0 (- (1- height) rows)
                                            width first visible more)
                (when (<= (length counter) width)
                  (list (make-render-operation :text (- width (length counter))
                                               (- height rows 2) counter
                                               :style '(:face :completion)))))))))))))
(progn
  (defun %text-width (text)
    (loop for grapheme in (cl-tty-kit:string-graphemes text)
          sum (max 1 (cl-tty-kit:grapheme-width grapheme))))
  (defun %clip-text (text width)
    (let ((used 0))
      (with-output-to-string (out)
        (dolist (grapheme (cl-tty-kit:string-graphemes text))
          (let ((size (max 1 (cl-tty-kit:grapheme-width grapheme))))
            (when (> (+ used size) width) (return))
            (write-string grapheme out)
            (incf used size))))))
  (defun %completion-window (count index limit)
    (let* ((more (> count limit))
           (visible (min count (max 0 (- limit (if more 1 0)))))
           (first (if (plusp visible)
                      (min (max 0 (- count visible))
                           (max 0 (- index (1- visible))))
                      0)))
      (values first visible more)))
  (defun %palette-geometry (width height count index)
    (let* ((panel-width (min 72 (max 0 (- width 4))))
           (limit (min 10 (max 0 (- height 4)))))
      (multiple-value-bind (first visible more)
          (%completion-window count index limit)
        (let* ((rows (+ visible (if more 1 0)))
               (panel-height (+ 3 rows)))
          (values (floor (- width panel-width) 2)
                  (floor (- height panel-height) 2)
                  panel-width first visible more))))))
(defun %render-minibuffer-cursor (session snapshot)
  (labels ((grapheme-advance (grapheme column)
             (if (string= grapheme (string #\Tab))
                 (- 8 (mod column 8))
                 (max 1
                      (cl-tty-kit:grapheme-width grapheme)
                      (if (find (code-char #xFE0F) grapheme) 2 0))))
           (cell-width (text)
             (let ((column 0))
               (dolist (grapheme (cl-tty-kit:string-graphemes text) column)
                 (incf column (grapheme-advance grapheme column))))))
    (let ((state loom/core/editor-session:*editor-state*))
      (when (and state
                 (eq session (loom/core/editor-session:editor-state-session state))
                 (loom/core/minibuffer:minibuffer-active-p
                  (loom/core/editor-session:editor-state-minibuffer state)))
        (let* ((minibuffer (loom/core/editor-session:editor-state-minibuffer state))
               (prompt (or (loom/core/minibuffer:minibuffer-prompt-string minibuffer) ""))
               (input (loom/core/minibuffer:minibuffer-input-string minibuffer))
               (point (loom/core/minibuffer:minibuffer-input-point minibuffer))
               (prefix (concatenate 'string prompt (subseq input 0 point)))
               (width (frame-snapshot-width snapshot))
               (height (frame-snapshot-height snapshot)))
          (if (and (string= prompt "M-x ") (>= width 6) (>= height 4))
              (multiple-value-bind (x y panel-width)
                  (%palette-geometry width height
                                     (length (minibuffer-completion-candidates minibuffer))
                                     (loom/core/minibuffer:minibuffer-completion-index minibuffer))
                (list (make-render-operation :cursor
                                             (+ x 1 (min (- panel-width 3) (cell-width prefix)))
                                             (1+ y) t)))
              (list (make-render-operation :cursor (min (1- width) (cell-width prefix))
                                           (1- height) t))))))))
(defun %candidate-operations (minibuffer candidate selected x y width)
  (let* ((style (if selected '(:face :completion-selected) '(:face :completion)))
         (input (loom/core/minibuffer:minibuffer-input-string minibuffer))
         (annotation (or (loom/core/minibuffer:minibuffer-completion-annotation
                          minibuffer candidate) ""))
         (annotation (%clip-text annotation (floor width 2)))
         (annotation-width (%text-width annotation))
         (label (%clip-text candidate
                            (max 0 (- width annotation-width
                                      (if (plusp annotation-width) 2 0)))))
         (operations
           (list (make-render-operation :text x y
                                        (make-string width :initial-element #\Space)
                                        :style style))))
    (when (plusp (length label))
      (push (make-render-operation :text x y label :style style) operations))
    (when (plusp annotation-width)
      (push (make-render-operation :text (+ x (- width annotation-width)) y
                                   annotation :style style)
            operations))
    (loop with start = 0
          for character across input
          for position = (position character candidate :start start :test #'char-equal)
          when position do
            (setf start (1+ position))
            (when (< position (length label))
              (push (make-render-operation
                     :text (+ x (%text-width (subseq label 0 position))) y
                     (string (char label position))
                     :style (if selected '(:face :isearch-current) '(:face :isearch-match)))
                    operations)))
    (nreverse operations)))
(defun %candidate-list-operations (minibuffer candidates x y width first visible more)
  (let ((index (loom/core/minibuffer:minibuffer-completion-index minibuffer))
        (operations nil))
    (loop for candidate in (subseq candidates first (+ first visible))
          for candidate-index from first
          for row from y
          do (setf operations
                   (nconc operations
                          (%candidate-operations minibuffer candidate (= candidate-index index)
                                                 x row width))))
    (when more
      (let ((row (+ y visible))
            (text (%clip-text (format nil "+~D more" (- (length candidates) visible)) width)))
        (setf operations
              (nconc operations
                     (list (make-render-operation :text x row
                                                  (make-string width :initial-element #\Space)
                                                  :style '(:face :completion))
                           (make-render-operation :text x row text
                                                  :style '(:face :completion)))))))
    operations))
(defun %palette-operations (minibuffer candidates width height)
  (let* ((count (length candidates))
         (index (loom/core/minibuffer:minibuffer-completion-index minibuffer))
         (prompt (or (loom/core/minibuffer:minibuffer-prompt-string minibuffer) ""))
         (input (loom/core/minibuffer:minibuffer-input-string minibuffer)))
    (multiple-value-bind (x y panel-width first visible more)
        (%palette-geometry width height count index)
      (let* ((inner (- panel-width 2))
             (rows (+ visible (if more 1 0)))
             (l1 (let ((capabilities loom/feature/ui-report:*terminal-capabilities*)) (and capabilities (loom/feature/ui-report:l1-enabled-p capabilities))))
             (horizontal (make-string inner :initial-element (if l1 #\─ #\-)))
             (border (concatenate 'string (if l1 "╭" "+") horizontal (if l1 "╮" "+")))
             (bottom (concatenate 'string (if l1 "╰" "+") horizontal (if l1 "╯" "+")))
             (empty-row (concatenate 'string (if l1 "│" "|") (make-string inner :initial-element #\Space) (if l1 "│" "|")))
             (counter (format nil "~D/~D" (if (plusp count) (1+ index) 0) count))
             (prompt-text (%clip-text (concatenate 'string prompt input) inner))
             (style '(:face :palette)))
        (append
         (list (make-render-operation :text 0 (1- height)
                                      (make-string width :initial-element #\Space) :style nil)
               (make-render-operation :text x y border :style style))
         (when (< (length counter) inner)
           (list (make-render-operation :text (+ x (- panel-width (length counter) 1)) y
                                        counter :style style)))
         (list (make-render-operation :text x (1+ y) empty-row :style style)
               (make-render-operation :text (1+ x) (1+ y) prompt-text :style style))
         (loop for row from (+ y 2) below (+ y 2 rows)
               collect (make-render-operation :text x row empty-row :style style))
         (%candidate-list-operations minibuffer candidates (1+ x) (+ y 2)
                                     inner first visible more)
         (list (make-render-operation :text x (+ y 2 rows) bottom :style style)))))))
(eval-when (:load-toplevel :execute)
  (register-session-hook :render
                         :feature/minibuffer-ui
                         (function %minibuffer-completion-render-operations))
  (register-session-hook :render
                         :feature/minibuffer-ui
                         (function %render-minibuffer-cursor)))
