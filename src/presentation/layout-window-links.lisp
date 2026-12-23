(in-package #:loom)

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
