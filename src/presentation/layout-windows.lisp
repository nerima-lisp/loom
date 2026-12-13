(in-package #:loom)

(defparameter +layout-mode-line-selected-style+ (quote (:face :mode-line-selected))
  "Style for the mode line of the selected leaf window.")

(defparameter +layout-mode-line-unselected-style+ (quote (:face :mode-line-unselected))
  "Style for the mode line of a leaf window that is not selected.")

(defun %layout-mode-line-text (renderer buffer &optional workspace-name)
  "Return BUFFER's complete mode line text before width clipping."
  (format nil "~{~A~}~@[  Workspace: ~A~]"
          (%layout-mode-line-parts renderer buffer)
          workspace-name))

(defparameter +layout-matching-paren-style+ (quote (:face :matching-paren))
  "Style marking the parenthesis at point and the one it pairs with.")

(defparameter +layout-region-style+ (quote (:face :region))
  "Style marking the active region.")

(defparameter +layout-diagnostic-style+ (quote (:face :diagnostic))
  "Style marking text covered by an LSP diagnostic.")

(defvar *layout-trace-last-entry* nil)
(defvar *layout-trace-last-warning-entry* nil)
