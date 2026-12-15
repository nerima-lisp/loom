(in-package #:loom)

(defun %layout-buffer-line-display (buffer line)
  "Return BUFFER's line with tabs expanded and source-to-display indexes."
  (let* ((tab-width (%layout-mode-tab-width (%layout-buffer-major-mode buffer)))
         (key (list (loom/core/buffer:buffer-version buffer)
                    (loom/core/buffer:buffer-narrow-start-offset buffer)
                    (loom/core/buffer:buffer-narrow-end-offset buffer)
                    tab-width))
         (cache (gethash buffer *layout-display-line-caches*)))
    (unless (and cache (equal key (car cache)))
      (setf cache (cons key (make-hash-table :test (function equal)))
            (gethash buffer *layout-display-line-caches*) cache))
    (let ((entry (or (gethash line (cdr cache))
                     (setf (gethash line (cdr cache))
                           (multiple-value-list
                            (%loom-renderer-expand-buffer-text
                             (%layout-visible-line buffer line) tab-width))))))
      (values-list entry))))

(defun %terminal-image-protocol ()
  "Return :KITTY or :SIXEL for the graphics protocol the startup probe found
the terminal to answer, or NIL when it answered neither."
  (let ((capabilities loom/feature/ui-report:*terminal-capabilities*))
    (when capabilities
      (cond ((eq (car (loom/feature/ui-report:capabilities-kitty-reply capabilities))
                 :ok)
             :kitty)
            ((loom/feature/ui-report:l3-enabled-p capabilities) :sixel)))))
(progn
  (defun %terminal-l1-p ()
    (let ((capabilities loom/feature/ui-report:*terminal-capabilities*))
      (and capabilities (loom/feature/ui-report:l1-enabled-p capabilities))))
  (defun %layout-draw-indent-guides (renderer text x y width start-column)
    (when (and (plusp (length text)) (char= (char text 0) #\Space) (%terminal-l1-p))
      (let ((style (loom/feature/face:%face-style :syntax-comment)))
        (loop for column from 0 below (min (length text) (+ start-column width))
              while (char= (char text column) #\Space)
              when (and (zerop (mod column 4))
                        (<= start-column column)
                        (< column (+ start-column width)))
                do (loom-renderer-write-string renderer (+ x (- column start-column)) y "│" :style style))))))

(defun %layout-line-image (buffer line)
  "Return the image link target of BUFFER's visible LINE and its cached image."
  (when (member (buffer-major-mode buffer) '(:markdown :org))
    (loom/feature/image:buffer-line-image
     buffer (%layout-visible-line buffer line))))

(defun %layout-image-rows (buffer line width)
  "Return how many rows below LINE hold its image: the picture's rows when the
terminal can draw it, one row for the [image: path] text, and 0 for no link."
  (multiple-value-bind (target image) (%layout-line-image buffer line)
    (cond ((null target) 0)
          ((and image (%terminal-image-protocol))
           (nth-value 1 (loom/feature/image:image-cell-size image width)))
          (t 1))))

(defun %layout-visible-image-rows (buffer line width text-rows sub-row)
  "Return the image rows of LINE still on screen when the window starts at
SUB-ROW of a line whose text spans TEXT-ROWS rows."
  (max 0 (- (%layout-image-rows buffer line width)
            (max 0 (- sub-row text-rows)))))

(defun %layout-draw-line-image (renderer buffer line x y width available sub-row)
  "Draw LINE's image block at (X, Y) when all of it fits in AVAILABLE rows and
is not scrolled into; otherwise leave its rows blank. Return the rows used."
  (let ((rows (%layout-image-rows buffer line width)))
    (if (zerop rows)
        0
        (let* ((text-rows (length (%layout-line-segments renderer buffer line width)))
               (visible (%layout-visible-image-rows buffer line width text-rows sub-row)))
          (cond ((zerop visible) 0)
                ((and (= visible rows) (<= rows available))
                 (multiple-value-bind (target image) (%layout-line-image buffer line)
                   (let ((protocol (and image (%terminal-image-protocol))))
                     (if protocol
                         (multiple-value-bind (sequence columns image-rows)
                             (loom/feature/image:image-terminal-sequence
                              image protocol width
                              (loom/feature/ui-report:capabilities-theme
                               loom/feature/ui-report:*terminal-capabilities*))
                           (loom-renderer-add-image
                            renderer x y columns image-rows protocol sequence))
                         (loom-renderer-write-string
                          renderer x y
                          (loom-renderer-truncate-string
                           renderer (format nil "[image: ~A]" target) width)
                          :style (loom/feature/face:%face-style :syntax-comment)))))
                 rows)
                (t (min visible available)))))))

(defun %cli-control-request-p (arguments &optional (options-ended-p nil))
  (when arguments
    (let ((argument (first arguments)))
      (cond
        ((and (not options-ended-p) (string= argument "--"))
         (%cli-control-request-p (rest arguments) t))
        ((and (not options-ended-p)
              (member argument
                      (list "--dump-catalog" "--help" "-h" "--version" "-V")
                      :test
                      (function string=))) t)
        ((and (not options-ended-p)
              (>= (length argument) 2)
              (string= argument "--" :end1 2)
              (not (position #\= argument))
              (eq (loom/core/editor-session:cli-option-value-kind argument)
                  :value))
         (%cli-control-request-p (cddr arguments) options-ended-p))
        (t (%cli-control-request-p (rest arguments) options-ended-p))))))

(defun %apply-render-session-hooks (session snapshot glyph-layout-function)
  "Apply immutable render-hook operations to SNAPSHOT for direct callers."
  (let* ((operations
           (loop for result in (loom/core/editor-session:run-session-hooks :render
                                                                           session
                                                                           snapshot)
                 append result))
         (tabbed-operations
           (loop for operation in operations
                 append (when (loom/core/editor-session:render-operation-p
                               operation)
                          (let ((text
                                  (loom/core/editor-session:render-operation-text
                                   operation)))
                            (when (and text (find (code-char 9) text))
                              (list
                               (cons
                                text
                                (loom/core/editor-session:render-operation-x
                                 operation)))))))))
    (loom/core/editor-session:apply-render-operations
     snapshot
     operations
     (lambda (text)
       (let ((tabbed-operation (first tabbed-operations)))
         (if (and tabbed-operation
                  (string= text (car tabbed-operation)))
             (progn
               (pop tabbed-operations)
               (funcall
                glyph-layout-function
                (nth-value
                 0
                 (%loom-renderer-expand-tabs
                  text :start-column (cdr tabbed-operation)))))
             (funcall glyph-layout-function text)))))))

(defun %render-root-frame (stream)
  (let* ((editor-state *editor-state*)
         (session (editor-state-session editor-state))
         (renderer (editor-state-renderer editor-state))
         (snapshot
          (%apply-render-session-hooks
           session
           (compose-frame editor-state)
           (function %loom-renderer-frame-glyph-layout)))
         (width
          (loom/core/editor-session:frame-snapshot-width snapshot))
         (height
          (loom/core/editor-session:frame-snapshot-height snapshot))
         (cells
          (let ((cells (make-array (* width height))))
            (dotimes (y height cells)
              (dotimes (x width)
                (multiple-value-bind (glyph style)
                    (loom/core/editor-session:frame-snapshot-cell snapshot x y)
                  (setf (aref cells (+ (* y width) x))
                        (list glyph
                              (if (and (consp style) (eq (first style) :face))
                                  (loom/feature/face:%face-style (second style))
                                  style)))))))))
    (multiple-value-bind (cursor-x cursor-y cursor-visible-p)
        (loom/core/editor-session:frame-snapshot-cursor snapshot)
      (let ((cursor
             (when cursor-x
               (cl-tty-kit:make-cursor :x cursor-x :y cursor-y
                                       :visible cursor-visible-p))))
        (loom-renderer-load-frame-cells renderer width height cells)
        (loom-renderer-present renderer :stream stream :cursor cursor
                                 :synchronized (%terminal-synchronized-output-p))))))

(defun %main-exit-code (&optional (argv (uiop:raw-command-line-arguments)))
  "Return the CLI exit code for ARGV without terminating the current process."
  (let ((*event-loop-render-function* (function %render-root-frame))
        (arguments (rest argv)))
    (cond
      ((equal arguments (list "--dump-catalog"))
       (write-line (loom/core/command:command-catalog-json))
       0)
      ((%cli-control-request-p arguments)
       (cl-cli:run-app *loom-app* :argv argv))
      (t (handler-case
             (%run-loom (%parse-startup-context arguments)
                        :render-frame-function *event-loop-render-function*)
           (cl-cli:cli-usage-error (condition)
             (format *error-output* "~&~A~%~%"
                     (cl-cli:cli-error-message condition))
             (cl-cli:print-app-help *loom-app* *error-output*)
             64))))))

(defun main ()
  "Dispatch UIOP's raw command-line arguments through the startup CLI boundary."
  (%install-loom-state-directory)
  (uiop:quit (%main-exit-code)))

(defun %presentation-hit-test-provider (session screen-x screen-y)
  (let ((state (%presentation-state-for-session session)))
    (when state
      (let* ((window-tree
               (loom/core/editor-session:editor-session-slice
                session :core/window-tree))
             (renderer (editor-state-renderer state))
             (frame-width (loom-renderer-width renderer))
             (frame-height (loom-renderer-height renderer)))
        (when (and (<= 0 screen-x) (< screen-x frame-width)
                   (<= 0 screen-y) (< screen-y frame-height))
          (dolist (window (loom/core/window-tree:window-tree-windows window-tree))
            (let ((result (%presentation-window-hit-test
                           session state renderer window screen-x screen-y)))
              (when result
                (return-from %presentation-hit-test-provider result))))
          nil)))))

(defun %presentation-window-hit-test
    (session state renderer window screen-x screen-y)
  (let* ((file-tree (and state (editor-state-file-tree state)))
         (window-x
           (+ (%layout-file-tree-width
               (and file-tree
                    (loom/feature/file-tree:file-tree-visible-p file-tree))
               (if state (loom-renderer-width renderer) screen-x))
              (loom/core/window-tree:window-x window)))
         (window-y (loom/core/window-tree:window-y window))
         (window-width (loom/core/window-tree:window-width window))
         (window-height (loom/core/window-tree:window-height window)))
    (multiple-value-bind (row column kind)
        (%presentation-hit-test-window-cell
         screen-x screen-y window-x window-y window-width window-height)
      (when row
        (let* ((buffer (loom/core/window-tree:window-buffer window))
               (gutter-width (%layout-window-gutter-width buffer window-width))
               (body-width (- window-width gutter-width)))
          (when (and (eq kind :window-blank)
                     (>= column gutter-width)
                     (plusp body-width))
            (let ((position
                    (%presentation-window-buffer-position
                     session renderer window row (- column gutter-width)
                     body-width)))
              (when position
                (return-from %presentation-window-hit-test
                  (loom/core/editor-session:make-hit-test-result
                   :core/presentation :buffer-text
                   :window window :buffer buffer :position position)))))
          (loom/core/editor-session:make-hit-test-result
           :core/presentation kind :window window))))))


(defun %presentation-window-buffer-position
    (session renderer window row body-column body-width)
  (let* ((buffer (loom/core/window-tree:window-buffer window))
         (line-count (loom/core/buffer:buffer-visible-line-count buffer))
         (scroll-line (loom/core/window-tree:window-scroll-line window))
         (truncate-p
           (loom/core/editor-session:buffer-truncate-lines-p session buffer)))
    (if truncate-p
        (let ((line (+ scroll-line row)))
          (when (< line line-count)
            (multiple-value-bind (text mapping)
                (%layout-buffer-line-display buffer line)
              (let* ((display-column
                       (loom-renderer-segment-column
                        renderer text (cons 0 (length text))
                        (+ (loom/core/window-tree:window-scroll-column window)
                           body-column))))
                (when (< display-column (length text))
                  (%presentation-buffer-position
                   buffer line
                   (%presentation-source-column mapping display-column)))))))
        (let ((line scroll-line)
              (sub-row (loom/core/window-tree:window-scroll-sub-row window))
              (visible-row 0))
          (progn
            (loop while (< line line-count)
                  for text = (nth-value 0 (%layout-buffer-line-display buffer line))
                  for segments = (%layout-line-segments renderer buffer line body-width)
                  do (progn
                       (loop for segment-index from sub-row below (length segments)
                             do (progn
                                  (when (= visible-row row)
                                    (let* ((segment (nth segment-index segments))
                                           (segment-width
                                             (loom-renderer-segment-cells
                                              renderer text segment (cdr segment))))
                                      (when (< body-column segment-width)
                                        (let ((display-column
                                                (loom-renderer-segment-column
                                                 renderer text segment body-column)))
                                          (return-from
                                           %presentation-window-buffer-position
                                            (%presentation-line-position
                                             buffer line display-column))))))
                                  (incf visible-row)))
                       (incf visible-row
                             (%layout-visible-image-rows
                              buffer line body-width (length segments) sub-row))
                       (incf line)
                       (setf sub-row 0)))
          nil)))))



(defun %presentation-buffer-position (buffer visible-line source-column)
  (let* ((visible-start (loom/core/buffer:buffer-narrow-start-offset buffer))
         (start-position
           (loom/core/buffer:buffer-offset-position buffer visible-start))
         (absolute-line
           (+ (loom/core/buffer:buffer-position-line start-position)
              visible-line))
         (absolute-column
           (+ source-column
              (if (zerop visible-line)
                  (loom/core/buffer:buffer-position-column start-position)
                  0)))
         (absolute-offset
           (loom/core/buffer:buffer-position-offset
            buffer absolute-line absolute-column)))
    (loom/core/buffer:buffer-visible-offset-position buffer absolute-offset)))
(defun %presentation-line-position (buffer line display-column)
  (multiple-value-bind (text mapping)
      (%layout-buffer-line-display buffer line)
    (when (< display-column (length text))
      (%presentation-buffer-position
       buffer line (%presentation-source-column mapping display-column)))))

(defun %presentation-state-for-session (session)
  (when (and *editor-state*
             (eq session (editor-state-session *editor-state*)))
    *editor-state*))

(defun compose-frame (editor-state)
  "Compose the current editor frame and return its immutable cell snapshot."
  (loom/core/buffer:with-buffer-visible-line-index-cache
    (let* ((*editor-state* editor-state)
           (renderer (editor-state-renderer editor-state))
           (width (loom-renderer-width renderer))
           (height (loom-renderer-height renderer))
           (file-tree (editor-state-file-tree editor-state))
           (file-tree-visible
             (loom/feature/file-tree:file-tree-visible-p file-tree))
           (window-tree (editor-state-window-tree editor-state))
           (workspace-manager (editor-state-workspaces editor-state))
           (workspace-name
             (and workspace-manager
                  (loom/feature/workspace:workspace-manager-current-name
                   workspace-manager)))
           (buffer-cell-function (function %layout-buffer-cell)))
      (multiple-value-bind (content-height minibuffer-row file-tree-width
                            window-area-width)
          (%layout-compute-regions width height file-tree-visible)
        (loom-renderer-clear renderer)
        (loom-renderer-clear-links renderer)
        (loom-renderer-clear-images renderer)
        (%layout-draw-frame-content renderer file-tree file-tree-visible
                                    file-tree-width window-area-width content-height
                                    window-tree buffer-cell-function workspace-name)
        (%layout-draw-frame-footer renderer editor-state width minibuffer-row)
        (let ((cursor (editor-cursor editor-state)))
          (loom/core/editor-session:make-frame-snapshot
           width height (%loom-renderer-frame-cells renderer)
           :cursor
           (list (cl-tty-kit:cursor-x cursor)
                 (cl-tty-kit:cursor-y cursor)
                 (cl-tty-kit:cursor-visible-p cursor))))))))

(defun %layout-draw-frame-footer (renderer editor-state width minibuffer-row)
  (let* ((minibuffer (editor-state-minibuffer editor-state))
         (window (loom/core/window-tree:window-tree-selected-window
                  (editor-state-window-tree editor-state)))
         (buffer (and window (loom/core/window-tree:window-buffer window))))
    (if (or (minibuffer-active-p minibuffer) (minibuffer-message-string minibuffer)
            (null buffer))
        (%layout-draw-minibuffer renderer minibuffer width minibuffer-row)
        (let ((diagnostic
                (find-if (lambda (item)
                           (let ((span (%layout-lsp-diagnostic-span buffer item))
                                 (point (buffer-point-offset buffer)))
                             (and span (<= (buffer-span-start span) point)
                                  (< point (buffer-span-end span)))))
                         (stable-sort (copy-list (%layout-buffer-diagnostics buffer)) (function <)
                                      :key (lambda (item)
                                             (%layout-diagnostic-severity item))))))
          (if diagnostic
              (let* ((message (loom/feature/lsp:lsp-diagnostic-message diagnostic))
                     (first-line (subseq message 0 (position #\Newline message))))
                (loom-renderer-write-string renderer 0 minibuffer-row
                  (loom-renderer-truncate-string renderer first-line width)))
              (%layout-draw-minibuffer renderer minibuffer width minibuffer-row))))))

(defun %layout-draw-frame-content (renderer file-tree file-tree-visible
                                    file-tree-width window-area-width
                                    content-height window-tree buffer-cell-function
                                    &optional workspace-name)
  (when file-tree-visible
    (%layout-draw-file-tree renderer file-tree file-tree-width content-height))
  (loom/core/window-tree:window-tree-resize
   window-tree window-area-width content-height)
  (dolist (window (loom/core/window-tree:window-tree-windows window-tree))
    (%layout-keep-point-visible renderer window))
  (%layout-draw-windows renderer window-tree file-tree-width
                        buffer-cell-function workspace-name))

(defun editor-cursor (editor-state)
  "Return the terminal cursor for EDITOR-STATE: the active minibuffer's input
position when a prompt is up, otherwise point in the selected window."
  (let* ((renderer (editor-state-renderer editor-state))
         (minibuffer (editor-state-minibuffer editor-state))
         (file-tree (editor-state-file-tree editor-state))
         (x-offset (%layout-file-tree-width
                    (and file-tree
                         (loom/feature/file-tree:file-tree-visible-p file-tree))
                    (loom-renderer-width renderer)))
         (window (loom/core/window-tree:window-tree-selected-window
                  (editor-state-window-tree editor-state))))
    (or (and minibuffer (%minibuffer-cursor renderer minibuffer))
        (%selected-window-cursor renderer window x-offset))))

(defun %selected-window-cursor (renderer window x-offset)
  "Return the cursor for WINDOW, offset by the file-tree width X-OFFSET."
  (multiple-value-bind (x y)
      (%selected-window-cursor-geometry renderer window x-offset)
    (if (and x y)
        (cl-tty-kit:make-cursor :x x :y y)
        (cl-tty-kit:make-cursor :visible nil))))

(defun %selected-window-cursor-geometry (renderer window x-offset)
  "Return the selected window cursor position, or NIL when it has no area."
  (let ((width (loom/core/window-tree:window-width window))
        (height (%layout-window-content-height window)))
    (unless (or (zerop width) (zerop height))
      (%window-cursor-position renderer window x-offset))))

(defun %window-cursor-position (renderer window x-offset)
  (let* ((buffer (loom/core/window-tree:window-buffer window))
         (line (buffer-visible-point-line buffer))
         (column (buffer-visible-point-column buffer))
         (window-x (loom/core/window-tree:window-x window)))
    (multiple-value-bind (screen-column screen-row gutter-width)
        (%layout-buffer-cell renderer window buffer line column)
      (values (min (+ x-offset window-x gutter-width screen-column)
                   (+ x-offset window-x
                      (1- (loom/core/window-tree:window-width window))))
              (+ (loom/core/window-tree:window-y window) screen-row)))))

(defun %layout-buffer-cell (renderer window buffer line column)
  "Return LINE/COLUMN's (COLUMN, ROW) within WINDOW's text body.

The completion popup and cursor both use this geometry so they stay anchored to
the same body cells."
  (let* ((window-width (loom/core/window-tree:window-width window))
         (gutter-width (%layout-window-gutter-width buffer window-width))
         (body-width (- window-width gutter-width)))
    (multiple-value-bind (column row)
        (if (loom/core/editor-session:buffer-truncate-lines-p *editor-state* buffer)
            (%truncated-cell renderer window buffer line column)
            (%wrapped-cell renderer window buffer body-width line column))
      (values column row gutter-width))))

(defun %minibuffer-cursor (renderer minibuffer)
  "Return the terminal cursor for an active MINIBUFFER, or NIL when it is not
accepting input.

The minibuffer has no point of its own -- MINIBUFFER-HANDLE-KEY only appends
and backspaces -- so the cursor belongs after the whole prompt-plus-input line
that %LAYOUT-DRAW-MINIBUFFER draws."
  (when (minibuffer-active-p minibuffer)
    (let* ((width (loom-renderer-width renderer))
           (text (%layout-minibuffer-line minibuffer))
           (column (%layout-screen-column renderer text (length text))))
      (cl-tty-kit:make-cursor
       :x (min column (max 0 (1- width)))
       :y (%layout-minibuffer-row (loom-renderer-height renderer))))))

(eval-when (:load-toplevel :execute)
  (setf *layout-buffer-cell-function* (function %layout-buffer-cell)
        *startup-load-user-init-function*
        (lambda ()
          (loom/feature/user-init:load-user-init))
        *startup-renderer-invalidate-function*
        (lambda (state)
          (loom-renderer-invalidate (editor-state-renderer state))))
  (loom/core/editor-session:register-hit-test-provider
   :core/presentation 0 (function %presentation-hit-test-provider)))

(defun %truncated-cell (renderer window buffer line column)
  "Return LINE/COLUMN's cell and row inside a one-row-per-line window."
  (multiple-value-bind (text mapping)
      (%layout-buffer-line-display buffer line)
    (values (- (%layout-screen-column
                renderer text
                (aref mapping (min (max column 0) (1- (length mapping)))))
               (loom/core/window-tree:window-scroll-column window))
            (- line (loom/core/window-tree:window-scroll-line window)))))

(defun %wrapped-cell (renderer window buffer width line column)
  "Return LINE/COLUMN's (COLUMN ROW) inside a window that wraps long lines.

The row is counted from the window's own (line, segment) origin, which
%LAYOUT-KEEP-WRAPPED-POINT-VISIBLE has already moved to keep point on screen;
the walk is therefore bounded by the window height."
  (multiple-value-bind (text mapping)
      (%layout-buffer-line-display buffer line)
    (let* ((display-column
             (aref mapping (min (max column 0) (1- (length mapping)))))
           (segments (loom-renderer-wrap-segments renderer text width))
           (index (%loom-segment-index segments display-column))
           (segment (nth index segments)))
      (values (loom-renderer-segment-cells
               renderer text segment display-column)
              (or (%layout-rows-between
                   renderer buffer width
                   (loom/core/window-tree:window-scroll-line window)
                   (loom/core/window-tree:window-scroll-sub-row window)
                   line index
                   (%layout-window-content-height window))
                  0)))))
(defun %layout-visible-buffer-cell (renderer window buffer line column)
  (let* ((window-width (loom/core/window-tree:window-width window))
         (gutter (%layout-window-gutter-width buffer window-width))
         (width (- window-width gutter))
         (height (%layout-window-content-height window)))
    (when (and (plusp width) (plusp height))
      (if (loom/core/editor-session:buffer-truncate-lines-p *editor-state* buffer)
          (multiple-value-bind (x y) (%truncated-cell renderer window buffer line column)
            (when (and (<= 0 y) (< y height))
              (values x y gutter)))
          (multiple-value-bind (text mapping) (%layout-buffer-line-display buffer line)
            (let* ((display-column (aref mapping (min (max column 0) (1- (length mapping)))))
                   (segments (loom-renderer-wrap-segments renderer text width))
                   (index (%loom-segment-index segments display-column))
                   (row (%layout-rows-between renderer buffer width
                                              (loom/core/window-tree:window-scroll-line window)
                                              (loom/core/window-tree:window-scroll-sub-row window)
                                              line index (1- height))))
              (when row
                (values (loom-renderer-segment-cells renderer text (nth index segments) display-column)
                        row gutter))))))))

(defun %layout-completion-labels (renderer items first visible)
  (loop for offset below visible
        collect (loom-renderer-truncate-string
                 renderer
                 (editor-completion-item-label
                  (nth (+ first offset) items))
                 +layout-completion-width+)))

(defun %layout-completion-rows (renderer completion)
  "Return visible labels and the selected row within them."
  (let* ((items (editor-completion-items completion))
         (count (length items))
         (visible (min count +layout-completion-rows+))
         (index (editor-completion-index completion))
         (first (%layout-completion-first-index index count visible)))
    (values (%layout-completion-labels renderer items first visible)
            (- index first))))

(defun %layout-completion-popup-item-count (completion)
  (min (length (editor-completion-items completion))
       +layout-completion-rows+))

(defun %layout-completion-origin
    (renderer window completion height &optional buffer-cell-function)
  "Return a popup origin when the anchor row is visible, its column is
nonnegative, and vertical placement fits; otherwise return NIL."
  (multiple-value-bind (column row)
      (funcall (or buffer-cell-function *layout-buffer-cell-function*)
               renderer
               window
               (loom/core/window-tree:window-buffer window)
               (editor-completion-line completion)
               (editor-completion-column completion))
    (when (and (<= 0 row) (< row height) (<= 0 column))
      (let ((popup-row (%layout-completion-popup-row
                       row
                       (%layout-completion-popup-item-count completion)
                       height)))
        (when popup-row
          (values column popup-row))))))

(defun %layout-active-completion (window)
  (let ((completion (and *editor-state*
                         (editor-state-completion *editor-state*))))
    (when (and completion
               (eq (editor-completion-buffer completion)
                   (loom/core/window-tree:window-buffer window))
               (editor-completion-items completion))
      completion)))

(defun %layout-completion-cells (renderer rows width column)
  (min (- width (min column (1- width)))
       (loop for text in rows
             maximize (loom-renderer-string-width renderer text))))

(defun %layout-draw-completion-row (renderer x y offset text selected cells)
  (loom-renderer-write-string
   renderer x (+ y offset)
   (cl-tty-kit:pad-string
    (loom-renderer-truncate-string renderer text cells)
    cells)
   :style (if (= offset selected)
              +layout-completion-selected-style+
              +layout-completion-style+)))

(defun %layout-draw-completion-popup (renderer window x-offset rows selected
                                       column row gutter-width)
  (let* ((window-width (loom/core/window-tree:window-width window))
         (width (- window-width gutter-width))
         (x (+ x-offset (loom/core/window-tree:window-x window)
               gutter-width (min column (1- width))))
         (y (+ row (loom/core/window-tree:window-y window)))
         (cells (%layout-completion-cells renderer rows width column)))
    (loop for text in rows
          for offset from 0
          do (%layout-draw-completion-row
              renderer x y offset text selected cells))))

(defun %layout-draw-completion-content
    (renderer window x-offset completion buffer-cell-function)
  (let* ((buffer (editor-completion-buffer completion))
         (window-width (loom/core/window-tree:window-width window))
         (gutter-width (%layout-window-gutter-width buffer window-width))
         (width (- window-width gutter-width))
         (height (%layout-window-content-height window)))
    (when (and (plusp width) (plusp height))
      (multiple-value-bind (rows selected)
          (%layout-completion-rows renderer completion)
        (multiple-value-bind (column row)
            (%layout-completion-origin renderer window completion height
                                       buffer-cell-function)
          (when column
            (%layout-draw-completion-popup
             renderer window x-offset rows selected column row gutter-width)))))))

(defun %layout-draw-completion
    (renderer window x-offset &optional buffer-cell-function)
  "Draw the active completion popup for WINDOW."
  (let ((completion (%layout-active-completion window)))
    (when completion
      (%layout-draw-completion-content
       renderer window x-offset completion
       (or buffer-cell-function *layout-buffer-cell-function*)))))

(defun %layout-buffer-diagnostics (buffer)
  (when *editor-state*
    (loom/feature/lsp:lsp-buffer-diagnostics
     (loom/core/editor-session:editor-state-session *editor-state*) buffer)))
(defun %layout-diagnostic-severity (diagnostic)
  (let ((severity (loom/feature/lsp:lsp-diagnostic-severity diagnostic)))
    (case severity ((1 2 3 4) severity) (otherwise 3))))

(defvar *mode-line-renderer* nil)

(defun %mode-line-status (buffer state)
  (declare (ignore state))
  (format nil "~A~A" (if (buffer-modified-p buffer) "*" "-")
          (if (buffer-read-only-p buffer) "%" "-")))

(defun %mode-line-buffer-name (buffer state)
  (declare (ignore state))
  (format nil " ~A" (buffer-name buffer)))

(progn
(defun %mode-line-position (buffer state)
  (declare (ignore state))
  (format nil "  Ln ~D, Col ~D" (1+ (buffer-visible-point-line buffer))
          (1+ (%layout-buffer-point-screen-column *mode-line-renderer* buffer))))
(defun %mode-line-breadcrumb (buffer state)
  (declare (ignore state))
  (when (eq (buffer-major-mode buffer) :common-lisp)
    (let* ((forms (loom/feature/syntax-highlighting:syntax-cached-forms-at
                   (%syntax-line-cache-for-buffer buffer) buffer
                   (buffer-point-line buffer) (buffer-point-column buffer)))
           (narrow-start (loom/core/buffer:buffer-narrow-start-offset buffer))
           (narrow-end (loom/core/buffer:buffer-narrow-end-offset buffer))
           (names (loop for form in forms for name = (third form)
                        when (and name
                                  (>= (loom/core/buffer:buffer-position-offset buffer (first form) (second form)) narrow-start)
                                  (<= (loom/core/buffer:buffer-position-offset buffer (first form) (fourth form)) narrow-end))
                          collect name into result
                        when (= (length result) 3) return result
                        finally (return result))))
      (when names (format nil "  ~{~A~^ > ~}" (reverse names)))))))

(eval-when (:load-toplevel :execute)
  (loom/core/editor-session:register-mode-line-segment :core/buffer :status 90 (function %mode-line-status))
  (loom/core/editor-session:register-mode-line-segment :core/buffer :buffer-name 80 (function %mode-line-buffer-name))
  (loom/core/editor-session:register-mode-line-segment :core/buffer :breadcrumb 40 (function %mode-line-breadcrumb))
  (loom/core/editor-session:register-mode-line-segment :core/buffer :position 50 (function %mode-line-position)))

(defun %layout-rendered-mode-line-segments (renderer buffer workspace-name)
  (let ((*mode-line-renderer* renderer))
    (loop for segment in (loom/core/editor-session:mode-line-segments)
          for name = (loom/core/editor-session:mode-line-segment-name segment)
          for text = (and (or (not (eq name :workspace)) workspace-name)
                          (funcall (loom/core/editor-session:mode-line-segment-renderer segment)
                                   buffer *editor-state*))
          when text collect
            (cons name
                  (if (eq name :major-mode)
                      (format nil "  ~C ~A"
                              (%layout-icon-kind
                               (case (buffer-major-mode buffer)
                                 ((:common-lisp :emacs-lisp) :lisp)
                                 (:nix :nix) (:markdown :markdown) (:org :org)
                                 (otherwise :other)))
                              (string-left-trim " " text))
                      text)))))

(defun %layout-mode-line-parts (renderer buffer)
  (mapcar (function cdr) (%layout-rendered-mode-line-segments renderer buffer nil)))

(defun %layout-middle-truncate (renderer text width)
  (if (<= (loom-renderer-string-width renderer text) width)
      text
      (if (zerop width) ""
          (loop with left = (ceiling (length text) 2)
                with right = left
                for candidate = (concatenate (quote string) (subseq text 0 left) "…" (subseq text right))
                when (<= (loom-renderer-string-width renderer candidate) width) return candidate
                do (if (> left (- (length text) right)) (decf left) (incf right))))))

(defun %layout-mode-line (renderer buffer &optional width workspace-name)
  "Render segments by priority, dropping the lowest first when space is limited. Keep the buffer name until last, shortening its middle with an ellipsis."
  (let* ((width (or width (loom-renderer-width renderer)))
         (parts (%layout-rendered-mode-line-segments renderer buffer workspace-name))
         (status (cdr (assoc :status parts)))
         (name (cdr (assoc :buffer-name parts)))
         (visible-status (%layout-truncate-to-width status width))
         (remaining (max 0 (- width (loom-renderer-string-width renderer visible-status))))
         (visible-name (if (<= (loom-renderer-string-width renderer name) remaining)
                           name
                           (cond ((= remaining 1) "…")
                                 ((plusp remaining)
                                  (concatenate (quote string) " " (%layout-middle-truncate renderer (subseq name 1) (1- remaining))))
                                 (t ""))))
         (selected (list (cons :status visible-status) (cons :buffer-name visible-name))))
    (decf remaining (loom-renderer-string-width renderer visible-name))
    (dolist (part parts)
      (unless (member (car part) (quote (:status :buffer-name)))
        (let ((part-width (loom-renderer-string-width renderer (cdr part))))
          (if (<= part-width remaining)
              (progn (push part selected) (decf remaining part-width))
              (return)))))
    (format nil "~{~A~}"
            (loop for part in parts
                  for selected-part = (assoc (car part) selected)
                  when selected-part collect (cdr selected-part)))))

(progn
(defun %layout-write-window-string (renderer x y text &key style)
  (loom-renderer-write-string renderer x y text :style style))
(defun %layout-draw-sticky-header (renderer window x-offset selected-p)
  (let* ((buffer (loom/core/window-tree:window-buffer window))
         (scroll (loom/core/window-tree:window-scroll-line window))
         (narrow-line (loom/core/buffer:buffer-narrow-start-line buffer))
         (absolute (+ scroll narrow-line)))
    (when (and (eq (buffer-major-mode buffer) :common-lisp)
               (> (%layout-window-content-height window) 1)
               (/= scroll (buffer-visible-point-line buffer)))
      (let* ((cache (%syntax-line-cache-for-buffer buffer))
             (forms (loom/feature/syntax-highlighting:syntax-cached-forms-at cache buffer absolute 0))
             (outer (car (last forms))))
        (when (and outer (< (first outer) absolute)
                   (or (> (first outer) narrow-line)
                       (and (= (first outer) narrow-line)
                            (= (loom/core/buffer:buffer-narrow-start-offset buffer)
                               (loom/core/buffer:buffer-position-offset buffer narrow-line 0)))))
          (let* ((text (loom/core/buffer:buffer-line buffer (first outer)))
                 (x (+ x-offset (loom/core/window-tree:window-x window)))
                 (y (loom/core/window-tree:window-y window))
                 (width (loom/core/window-tree:window-width window))
                 (gutter (%layout-window-gutter-width buffer width (%layout-buffer-visible-line-count buffer)))
                 (body-x (%layout-window-body-x (+ x gutter) selected-p)))
            (%layout-write-window-string renderer x y (make-string width :initial-element #\Space))
            (loom/feature/syntax-highlighting:syntax-draw-highlighted-line
             renderer text body-x y (- width gutter) :common-lisp 0
             (loom/feature/syntax-highlighting:syntax-cached-line-tokens cache buffer (first outer) text)))))))))

(defun %layout-draw-window-buffer
    (renderer window x-offset &optional height selected-p)
  "Draw WINDOW's buffer in whichever line-display mode that buffer selects.

When HEIGHT is supplied, draw only that many rows, leaving the caller to draw
the mode line or another footer in the remaining window rows."
  (let* ((buffer (loom/core/window-tree:window-buffer window))
         (x (+ x-offset (loom/core/window-tree:window-x window)))
         (y (loom/core/window-tree:window-y window))
         (width (loom/core/window-tree:window-width window))
         (height (or height (loom/core/window-tree:window-height window)))
         (scroll-line (loom/core/window-tree:window-scroll-line window))
         (scroll-sub-row (loom/core/window-tree:window-scroll-sub-row window))
         (scroll-column (loom/core/window-tree:window-scroll-column window))
         (line-count (%layout-buffer-visible-line-count buffer))
         (truncate-p
           (loom/core/editor-session:buffer-truncate-lines-p
            *editor-state* buffer)))
    (let* ((gutter-width
             (%layout-window-gutter-width buffer width line-count))
           (body-x (%layout-window-body-x (+ x gutter-width) selected-p))
           (body-width (- width gutter-width)))
      (labels ((draw-number (line row)
                 (let* ((diagnostic-width (nth-value 1 (%layout-window-gutter-width buffer width line-count)))
                        (number-width (- gutter-width diagnostic-width)))
                   (when (plusp number-width)
                     (%layout-write-window-string
                      renderer (+ x diagnostic-width) (+ y row)
                      (format nil "~vD " (1- number-width) (1+ line))
                      :style (loom/feature/face:%face-style :line-number)))))
               (draw-gutter ()
                 (when (plusp gutter-width)
                   (if truncate-p
                       (loop for line from scroll-line
                             for row from 0 below
                               (min height (max 0 (- line-count scroll-line)))
                             do (draw-number line row))
                       (let ((row 0)
                             (line scroll-line)
                             (sub-row scroll-sub-row))
                         (loop while (and (< row height) (< line line-count))
                               do (let* ((text
                                           (nth-value
                                            0
                                            (%layout-buffer-line-display buffer line)))
                                         (segments
                                           (loom-renderer-wrap-segments
                                            renderer text body-width)))
                                    (loop for segment-index from sub-row
                                          below (length segments)
                                          while (< row height)
                                          do (when (zerop segment-index)
                                               (draw-number line row))
                                             (incf row))
                                    (incf row
                                          (%layout-visible-image-rows
                                           buffer line body-width
                                           (length segments) sub-row))
                                    (incf line)
                                    (setf sub-row 0))))))))
        (if truncate-p
            (%layout-draw-truncated-buffer
             renderer buffer body-x y body-width height scroll-line
             scroll-column line-count)
            (%layout-draw-wrapped-buffer
             renderer buffer body-x y body-width height scroll-line
             scroll-sub-row line-count))
        (draw-gutter)))))

(defun %layout-draw-truncated-buffer
    (renderer buffer x y width height start-line start-column line-count)
  (let ((mode (buffer-major-mode buffer)))
    (loop for line from start-line
          for row from 0 below height
          while (< line line-count)
          do (multiple-value-bind (text mapping ranges)
                 (%layout-buffer-line-display buffer line)
               (declare (ignore mapping))
               (loom/feature/syntax-highlighting:syntax-draw-highlighted-line
                renderer text x (+ y row) width mode start-column
                (%prepare-syntax-line-tokens buffer line text))
               (%layout-draw-control-ranges renderer text ranges x (+ y row)
                                            width start-column)
               (%layout-draw-indent-guides renderer text x (+ y row) width start-column)))))

(defun %layout-draw-window-overlays
    (renderer leaf x-offset selected-p buffer-cell-function)
  (let* ((buffer (loom/core/window-tree:window-buffer leaf))
         (mode (buffer-major-mode buffer))
         (display-lines
           (when (or (eq mode :markdown) (eq mode :org))
             (loom/feature/mode:major-mode-display-lines
              (buffer-visible-text buffer)
              mode))))
    (%layout-draw-window-buffer
     renderer leaf x-offset (%layout-window-content-height leaf) selected-p)
    (%layout-draw-mode-display-lines
     renderer leaf buffer x-offset display-lines
     (loom/core/window-tree:window-scroll-line leaf))
    (%layout-draw-diagnostics renderer leaf x-offset)
    (%layout-draw-region renderer leaf x-offset)
    (%layout-draw-matching-paren renderer leaf x-offset)
    (progn (%layout-draw-isearch renderer leaf x-offset) (%layout-draw-sticky-header renderer leaf x-offset selected-p))
    (progn
      (%layout-draw-completion renderer leaf x-offset buffer-cell-function)
      (when selected-p (%layout-draw-hover renderer leaf x-offset)))))
(defun %layout-draw-hover (renderer window x-offset)
  (let* ((hover (loom/feature/lsp:lsp-hover-display
                 (editor-state-session *editor-state*)))
         (buffer (loom/core/window-tree:window-buffer window)))
    (when (and hover (eq buffer (first hover)))
      (destructuring-bind (hover-buffer line character content) hover
        (declare (ignore hover-buffer))
        (multiple-value-bind (column row gutter)
            (%layout-buffer-cell renderer window buffer line character)
          (let* ((window-width (loom/core/window-tree:window-width window))
                 (height (%layout-window-content-height window))
                 (all-lines (uiop:split-string content :separator (string #\Newline)))
                 (lines (subseq all-lines 0 (min 10 (length all-lines))))
                 (box-width (min window-width (+ 2 (loop for text in lines
                                                         maximize (loom-renderer-string-width renderer text)))))
                 (count (min (length lines) (max 0 (- height 2))))
                 (box-height (+ count 2))
                 (left (min (+ gutter column) (max 0 (- window-width box-width))))
                 (top (if (<= (+ row 1 box-height) height)
                          (1+ row) (max 0 (- row box-height))))
                 (x (+ x-offset (loom/core/window-tree:window-x window) left))
                 (y (+ (loom/core/window-tree:window-y window) top))
                 (style (loom/feature/face:%face-style :hover)))
            (when (and (>= box-width 3) (>= height 3) (plusp count))
              (let* ((l1 (%terminal-l1-p))
                     (horizontal (make-string (- box-width 2) :initial-element (if l1 #\─ #\-)))
                     (edge (concatenate 'string (if l1 "╭" "+") horizontal (if l1 "╮" "+")))
                     (bottom (concatenate 'string (if l1 "╰" "+") horizontal (if l1 "╯" "+")))
                     (side (if l1 "│" "|")))
                (%layout-write-window-string renderer x y edge :style style)
                (loop for text in lines for index below count
                      for visible = (loom-renderer-truncate-string renderer text (- box-width 2))
                      for padding = (- box-width 2 (loom-renderer-string-width renderer visible))
                      do (%layout-write-window-string renderer x (+ y index 1)
                           (concatenate (quote string) side visible
                                        (make-string padding :initial-element #\Space) side)
                           :style style))
                (%layout-write-window-string renderer x (+ y count 1) bottom :style style)))))))))

(defun %layout-draw-window-mode-line (renderer window x-offset selected-p
                                      &optional workspace-name)
  "Draw WINDOW's mode line across its last row when the leaf has an area."
  (let ((width (loom/core/window-tree:window-width window))
        (height (loom/core/window-tree:window-height window)))
    (when (and (plusp width) (plusp height))
      (let* ((inner-width (max 0 (- width 2)))
             (text (%layout-mode-line renderer (loom/core/window-tree:window-buffer window)
                                      inner-width (and selected-p workspace-name)))
             (padding (make-string (- inner-width (loom-renderer-string-width renderer text))
                                   :initial-element #\Space))
             (display (if (= width 1)
                          (string (code-char #xE0B6))
                          (format nil "~C~A~A~C" (code-char #xE0B6) text padding
                                  (code-char #xE0B4)))))
        (%layout-write-window-string
         renderer (+ x-offset (loom/core/window-tree:window-x window))
         (+ (loom/core/window-tree:window-y window) (1- height)) display
         :style (if selected-p +layout-mode-line-selected-style+
                    +layout-mode-line-unselected-style+))))))

(defun %layout-draw-window-separator (renderer leaf x-offset)
  (when (and (plusp (loom/core/window-tree:window-x leaf))
             (plusp (loom/core/window-tree:window-height leaf)))
    (loom-renderer-draw-vertical-line
     renderer (1- (+ x-offset (loom/core/window-tree:window-x leaf)))
     (loom/core/window-tree:window-y leaf)
     (loom/core/window-tree:window-height leaf)))
  (when (and (plusp (loom/core/window-tree:window-y leaf))
             (plusp (loom/core/window-tree:window-width leaf)))
    (loom-renderer-draw-horizontal-line
     renderer (+ x-offset (loom/core/window-tree:window-x leaf))
     (1- (loom/core/window-tree:window-y leaf))
     (loom/core/window-tree:window-width leaf)))
  renderer)

(defun %terminal-synchronized-output-p ()
  "Return true when the startup probe found DEC private mode 2026 supported.

The same evidence gates OSC 8 file links: a terminal that answers the probe's
mode query is recent enough to take both sequences, and a silent one gets
neither."
  (let ((capabilities loom/feature/ui-report:*terminal-capabilities*))
    (and capabilities
         (loom/feature/ui-report:synchronized-output-p capabilities))))

(defun %layout-link-spans (buffer line text)
  "Return the (START END PATH) file-path spans of LINE of BUFFER, whose text is
TEXT, from whichever list feature owns BUFFER."
  (append (loom/feature/buffer-menu:buffer-menu-link-spans buffer line text)
          (loom/feature/git:git-status-link-spans buffer line text)
          (loom/feature/lsp:lsp-diagnostics-link-spans buffer line text)))

(defun %layout-add-span-links (renderer window x-offset buffer line text span)
  "Record SPAN of LINE as hyperlinks on the screen cells where WINDOW draws it.

A span that wraps onto another row becomes one link per row; characters that
scroll out of the window or off its right edge are left unlinked."
  (destructuring-bind (start end path) span
    (let* ((uri (loom-renderer-file-uri path))
           (left (+ x-offset (loom/core/window-tree:window-x window)))
           (right (+ left (loom/core/window-tree:window-width window)))
           (top (loom/core/window-tree:window-y window))
           (rows (%layout-window-content-height window))
           (run-x nil) (run-y nil) (run-end nil) (run-text nil))
      (flet ((flush ()
               (when run-x
                 (loom-renderer-add-link renderer run-x run-y (- run-end run-x) uri
                                         (coerce (nreverse run-text) 'string))
                 (setf run-x nil run-text nil))))
        (loop for column from start below end
              do (multiple-value-bind (cell-column row gutter)
                     (%layout-visible-buffer-cell renderer window buffer line column)
                   (let* ((x (and row (+ left gutter cell-column)))
                          (width (loom-renderer-string-width
                                  renderer (string (char text column))))
                          (y (and row (+ top row))))
                     (when (and row (plusp width) (<= left x)
                                (<= (+ x width) right) (< -1 row rows))
                       (unless (and run-x (= y run-y) (= x run-end))
                         (flush)
                         (setf run-x x run-y y run-end x))
                       (setf run-end (+ x width))
                       (push (char text column) run-text)))))
        (flush)))))

(defun %layout-draw-window-links (renderer window x-offset)
  "Record a file hyperlink for each path the list buffer in WINDOW shows."
  (let* ((buffer (loom/core/window-tree:window-buffer window))
         (first-line (loom/core/window-tree:window-scroll-line window))
         (end-line (min (%layout-buffer-visible-line-count buffer)
                        (+ first-line (%layout-window-content-height window)))))
    (loop for line from first-line below end-line
          for text = (buffer-visible-line buffer line)
          do (dolist (span (%layout-link-spans buffer line text))
               (%layout-add-span-links renderer window x-offset buffer line
                                       text span)))))

(defun %layout-draw-windows (renderer window-tree x-offset
                             buffer-cell-function &optional workspace-name)
  "Draw every leaf window and the separators in WINDOW-TREE."
  (let ((leaves (loom/core/window-tree:window-tree-windows window-tree))
        (selected (loom/core/window-tree:window-tree-selected-window window-tree)))
    (dolist (leaf leaves)
      (%layout-draw-window-overlays renderer leaf x-offset
                                    (eq leaf selected) buffer-cell-function)
      (when (%terminal-synchronized-output-p)
        (%layout-draw-window-links renderer leaf x-offset)))
    (dolist (leaf leaves)
      (%layout-draw-window-separator renderer leaf x-offset))
    (dolist (leaf leaves)
      (%layout-draw-window-mode-line renderer leaf x-offset (eq leaf selected) workspace-name)))
  renderer)

(defun %layout-lsp-diagnostic-span (buffer diagnostic)
  (let* ((range (loom/feature/lsp:lsp-diagnostic-range diagnostic))
         (start (loom/feature/lsp:lsp-range-start range))
         (end (loom/feature/lsp:lsp-range-end range)))
    (handler-case
        (let* ((start-offset
                 (buffer-position-offset
                  buffer
                  (loom/feature/lsp:lsp-position-line start)
                  (loom/feature/lsp:lsp-character-to-column
                   (buffer-line buffer (loom/feature/lsp:lsp-position-line start))
                   (loom/feature/lsp:lsp-position-character start))))
               (end-offset
                 (buffer-position-offset
                  buffer
                  (loom/feature/lsp:lsp-position-line end)
                  (loom/feature/lsp:lsp-character-to-column
                   (buffer-line buffer (loom/feature/lsp:lsp-position-line end))
                   (loom/feature/lsp:lsp-position-character end))))
               (visible-start (buffer-narrow-start-offset buffer))
               (visible-end (buffer-narrow-end-offset buffer))
               (clipped-start (max start-offset visible-start))
               (clipped-end (min end-offset visible-end)))
          (when (or (< clipped-start clipped-end)
                    (and (= start-offset end-offset)
                         (<= visible-start start-offset visible-end)))
            (make-buffer-span clipped-start clipped-end)))
      (error () nil))))

(defun %layout-draw-diagnostics (renderer window x-offset)
  (let* ((buffer (loom/core/window-tree:window-buffer window))
         (diagnostics (%layout-buffer-diagnostics buffer))
         (ordered (stable-sort (copy-list diagnostics) (function >)
                               :key (lambda (diagnostic)
                                      (%layout-diagnostic-severity diagnostic))))
         (line-best (make-hash-table)))
    (dolist (diagnostic ordered)
      (let* ((severity (%layout-diagnostic-severity diagnostic))
             (face (case severity (1 :gutter-diagnostic) (2 :syntax-number)
                                  (4 :syntax-comment) (otherwise :syntax-delimiter)))
             (color (cdr (assoc :fg (loom/feature/face:%face-style face))))
             (style (if (= (length color) 3)
                        (list :curly-underline (cons :underline-color color))
                        (list :underline)))
             (span (%layout-lsp-diagnostic-span buffer diagnostic)))
        (when span
          (%layout-draw-span renderer window x-offset span style)
          (multiple-value-bind (first first-column last last-column)
              (%layout-span-line-bounds buffer span)
            (declare (ignore first-column))
            (loop for line from (max first (loom/core/window-tree:window-scroll-line window))
                  to (min last (+ (loom/core/window-tree:window-scroll-line window)
                                  (%layout-window-content-height window)))
                  unless (and (= line last) (zerop last-column) (/= first last))
                    do (setf (gethash line line-best) diagnostic))))))
    (maphash
     (lambda (line diagnostic)
       (let* ((width (loom/core/window-tree:window-width window))
              (x (+ x-offset (loom/core/window-tree:window-x window)))
              (window-y (loom/core/window-tree:window-y window))
              (severity (%layout-diagnostic-severity diagnostic))
              (face (case severity (1 :gutter-diagnostic) (2 :syntax-number)
                                   (4 :syntax-comment) (otherwise :syntax-delimiter)))
              (diagnostic-width (nth-value 1 (%layout-window-gutter-width buffer width))))
         (when (plusp diagnostic-width)
           (multiple-value-bind (column row gutter)
               (%layout-visible-buffer-cell renderer window buffer line 0)
             (declare (ignore column gutter))
             (when row
               (%layout-write-window-string renderer x (+ window-y row)
                 (string (case severity (1 #\E) (2 #\W) (4 #\H) (otherwise #\I)))
                 :style (loom/feature/face:%face-style face)))))
         (multiple-value-bind (column row gutter)
             (%layout-visible-buffer-cell renderer window buffer line
                                          (length (%layout-visible-line buffer line)))
           (when (and row (<= 0 column))
             (let* ((message (loom/feature/lsp:lsp-diagnostic-message diagnostic))
                    (first-line (subseq message 0 (position #\Newline message)))
                    (available (- width gutter column 1)))
               (when (plusp available)
                 (%layout-write-window-string renderer (+ x gutter column 1) (+ window-y row)
                   (loom-renderer-truncate-string renderer first-line available)
                   :style (loom/feature/face:%face-style :syntax-comment))))))))
     line-best)))

(defun %layout-draw-region (renderer window x-offset)
  (let ((span (buffer-active-region-span
               (loom/core/window-tree:window-buffer window))))
    (when span
      (%layout-draw-span renderer window x-offset span +layout-region-style+))))

(defun %layout-draw-matching-paren-at (renderer window x-offset buffer start local)
  (let ((position (buffer-visible-offset-position buffer (+ start local))))
    (when position
      (%layout-draw-line-run
       renderer window x-offset
       (buffer-position-line position)
       (buffer-position-column position)
       (1+ (buffer-position-column position))
       +layout-matching-paren-style+))))

(defun %layout-draw-matching-paren (renderer window x-offset)
  "Mark the parenthesis point is adjacent to, together with its partner."
  (let* ((buffer (loom/core/window-tree:window-buffer window))
         (candidate-p
           (or (buffer-narrowed-p buffer)
               (let* ((line (%layout-visible-line
                             buffer (buffer-point-line buffer)))
                      (column (buffer-point-column buffer)))
                 (or (and (< column (length line))
                          (find (char line column) "()[]{}"))
                     (and (plusp column)
                          (find (char line (1- column)) "()[]{}")))))))
    (when candidate-p
      (let* ((start (buffer-narrow-start-offset buffer))
             (text (buffer-visible-text buffer))
             (offset (max 0 (min (length text)
                                 (- (buffer-point-offset buffer) start)))))
        (multiple-value-bind (paren match) (%matching-paren-offset text offset)
          (when (and paren match)
            (dolist (local (list paren match))
              (%layout-draw-matching-paren-at
               renderer window x-offset buffer start local))))))))

(defun %visual-row-layout (session buffer logical-line window-width)
  (let ((renderer (editor-state-renderer session)))
    (when renderer
      (let ((visible-line (- logical-line (loom/core/buffer:buffer-narrow-start-line buffer))))
        (multiple-value-bind (visible-text visible-mapping)
            (%layout-buffer-line-display buffer visible-line)
          (let* ((entry (if (loom/core/buffer:buffer-narrowed-p buffer)
                            (let* ((cache (cdr (gethash buffer *layout-display-line-caches*)))
                                   (key (list :absolute logical-line)))
                              (or (gethash key cache)
                                  (setf (gethash key cache)
                                        (multiple-value-list
                                         (%loom-renderer-expand-buffer-text
                                          (buffer-line buffer logical-line)
                                          (%layout-mode-tab-width (buffer-major-mode buffer)))))))
                            (list visible-text visible-mapping)))
                 (text (first entry))
                 (mapping (second entry))
                 (prefix-widths (%loom-renderer-cell-prefix-widths text))
                 (body-width (- window-width (%layout-window-gutter-width buffer window-width)))
                 (ranges (loom-renderer-wrap-segments renderer text body-width))
                 (source-column 0)
                 (last-column (1- (length mapping))))
            (loop for range in ranges
                  collect (let ((start source-column))
                            (loop while (and (< source-column last-column)
                                             (< (aref mapping source-column) (cdr range)))
                                  do (incf source-column))
                            (let* ((end source-column)
                                   (segment-start (aref prefix-widths (car range)))
                                   (widths (make-array (1+ (- end start)) :initial-element 0)))
                              (loop for column from start to end
                                    for index from 0
                                    do (setf (aref widths index)
                                             (- (aref prefix-widths (aref mapping column)) segment-start)))
                              (list start end widths))))))))))

(defun %layout-window-body-x (body-x selected-p)
  (when selected-p
    (%layout-record-selected-body-x body-x))
  body-x)

(defun %layout-record-selected-body-x (body-x)
  (let ((trace-file (uiop:getenv "LOOM_TRACE_LAYOUT")))
    (if (null trace-file)
        (when (or *layout-trace-last-entry*
                  *layout-trace-last-warning-entry*)
          (setf *layout-trace-last-entry* nil
                *layout-trace-last-warning-entry* nil))
        (unless (and *layout-trace-last-entry*
                     (string= trace-file
                              (car *layout-trace-last-entry*))
                     (eql body-x
                          (cdr *layout-trace-last-entry*)))
          (handler-case
              (progn
                (when (zerop (length trace-file))
                  (error "LOOM_TRACE_LAYOUT path must not be empty"))
                (let* ((trace-path
                         (uiop:parse-native-namestring trace-file))
                       (line
                         (json-kit:stringify
                          (json-kit:make-json-object
                           (list (cons "body_x" body-x))))))
                  (when (wild-pathname-p trace-path)
                    (error "LOOM_TRACE_LAYOUT path must not contain wildcards"))
                  (with-open-file (stream trace-path
                                          :direction :output
                                          :if-exists :append
                                          :if-does-not-exist :create)
                    (write-line line stream)
                    (finish-output stream)))
                (setf *layout-trace-last-entry* (cons trace-file body-x))
                (when (and *layout-trace-last-warning-entry*
                           (string= trace-file
                                    (car *layout-trace-last-warning-entry*))
                           (eql body-x
                                (cdr *layout-trace-last-warning-entry*)))
                  (setf *layout-trace-last-warning-entry* nil))
                nil)
            (error (condition)
              (unless (and *layout-trace-last-warning-entry*
                           (string= trace-file
                                    (car *layout-trace-last-warning-entry*))
                           (eql body-x
                                (cdr *layout-trace-last-warning-entry*)))
                (setf *layout-trace-last-warning-entry*
                      (cons trace-file body-x))
                (handler-case
                    (let ((logger
                            (log-kit:make-logger
                             :name "loom.layout-trace"
                             :handler
                             (log-kit:make-text-handler :stream *error-output*)
                             :level log-kit:+level-warn+)))
                      (log-kit:log-warn
                       logger
                       "Could not append LOOM_TRACE_LAYOUT"
                       :error-type (type-of condition)))
                  (error () nil)))))))))

(eval-when (:load-toplevel :execute)
  (register-visual-row-layout :core/presentation
                              (function %visual-row-layout)))

(defun %layout-draw-control-ranges (renderer text ranges x y width start-column)
  (dolist (range ranges)
    (destructuring-bind (start end cell) range
      (let* ((visible-start (max cell start-column))
             (visible-end (min (+ cell (- end start)) (+ start-column width))))
        (when (< visible-start visible-end)
          (loom-renderer-write-string renderer (+ x (- visible-start start-column)) y
           (subseq text (+ start (- visible-start cell))
                   (+ start (- visible-end cell)))
           :style (quote (:face :control-character))))))))

(defun %layout-window-point-position (window)
  (let ((buffer (loom/core/window-tree:window-buffer window)))
    (if (and *editor-state*
             (eq window (loom/core/window-tree:window-tree-selected-window
                         (editor-state-window-tree *editor-state*))))
        (values (buffer-visible-point-line buffer)
                (buffer-visible-point-column buffer))
        (let* ((offset (max (loom/core/buffer:buffer-narrow-start-offset buffer)
                            (min (loom/core/window-tree:window-point-offset window)
                                 (loom/core/buffer:buffer-narrow-end-offset buffer))))
               (position (loom/core/buffer:buffer-visible-offset-position buffer offset)))
          (values (loom/core/buffer:buffer-position-line position)
                  (loom/core/buffer:buffer-position-column position))))))
