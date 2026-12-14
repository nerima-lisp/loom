(in-package #:loom/feature/git)

(defparameter *git-command-timeout-seconds* 30
  "Maximum seconds allowed for one Git command invocation.")

(defmacro define-git-operation (name lambda-list documentation subcommand arguments)
  "Define a captured Git operation from declarative command metadata.

ARGUMENTS is evaluated in the lexical environment established by LAMBDA-LIST;
the generated function owns the process boundary while callers only provide
domain arguments."
  `(defun ,name ,lambda-list
     ,documentation
    (resilience-kit:call-with-deadline
     (lambda ()
       (vcs-kit:run-git nil ,subcommand ,arguments
                        :directory directory
                        :timeout *git-command-timeout-seconds*))
     :timeout *git-command-timeout-seconds*
     :operation ,(string-downcase (symbol-name name)))))

(define-git-operation run-git-status (&key directory)
  "Run Git status in DIRECTORY and return its captured process result."
  "status"
  '("--short" "--branch"))

(define-git-operation run-git-diff (&key directory staged)
  "Run Git diff in DIRECTORY and return its captured process result."
  "diff"
  (and staged '("--cached")))

(define-git-operation run-git-stage (path &key directory)
  "Stage PATH in DIRECTORY and return its captured process result."
  "add"
  (list "--" path))
(defun run-git-structured-status (&key directory)
  (resilience-kit:call-with-deadline
   (lambda ()
     (vcs-kit:vcs-status-structured
      (vcs-kit:make-vcs-repository
       directory :default-timeout *git-command-timeout-seconds*)
      :untracked-files :all))
   :timeout *git-command-timeout-seconds*
   :operation "git-status"))
  (setf *git-structured-status-reader* (function run-git-structured-status))
  (define-git-operation run-git-discard (path &key directory)
    "Discard unstaged changes to PATH in DIRECTORY."
    "restore"
    (list "--worktree" "--" path))
  (define-git-operation run-git-path-diff (path &key directory staged)
    "Return the diff for PATH in DIRECTORY."
    "diff"
    (append (when staged (list "--cached")) (list "--" path)))

(define-git-operation run-git-unstage (path &key directory)
  "Remove PATH from the index in DIRECTORY and return its captured process
result."
  "restore"
  (list "--staged" "--" path))
(setf *git-file-operation-runners* (list (cons :stage (function run-git-stage)) (cons :unstage (function run-git-unstage)) (cons :discard (function run-git-discard)) (cons :diff (function run-git-path-diff))))

(define-git-operation run-git-branch (&key directory)
  "Return the current symbolic branch in DIRECTORY."
  "symbolic-ref"
  (quote ("--quiet" "--short" "HEAD")))

(defvar *mode-line-branches* (make-hash-table :test (function eq) :weakness :key))

(defun %refresh-mode-line-branch (session buffer)
  (declare (ignore session))
  (let ((path (buffer-path buffer)))
    (setf (gethash buffer *mode-line-branches*)
          (when path
            (handler-case
                (let* ((result (run-git-branch :directory (uiop:pathname-directory-pathname path)))
                       (branch (and (vcs-kit:process-success-p result)
                                    (string-trim (quote (#\Space #\Tab #\Newline #\Return))
                                                 (vcs-kit:process-result-stdout result)))))
                  (and branch (plusp (length branch)) branch))
              (vcs-kit:git-error () nil))))))

(defun %mode-line-git-branch (buffer state)
  (declare (ignore state))
  (let ((branch (gethash buffer *mode-line-branches*)))
    (when branch (format nil "  Git:~A" branch))))
