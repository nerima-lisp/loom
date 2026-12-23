(in-package #:loom)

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
