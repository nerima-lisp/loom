
(require :asdf)

(defconstant +coverage-timeout-seconds+ 1800)
(defconstant +coverage-test-timeout-ms+ 120000)
(defconstant +coverage-source-directories+ '(#P"src/" #P"packages/"))

(defun %required-function (package-name symbol-name)
  (let ((symbol (find-symbol symbol-name package-name)))
    (unless (and symbol (fboundp symbol))
      (error "Package ~A does not provide function ~A."
             package-name symbol-name))
    (symbol-function symbol)))

(defvar *coverage-slice-system-names* nil)

(defun %coverage-discover-slice-systems (packages-directory)
  (labels ((collect-asd-files (directory)
             (append (remove-if-not
                      (lambda (pathname)
                        (string-equal (pathname-type pathname) "asd"))
                      (uiop:directory-files directory))
                     (mapcan #'collect-asd-files
                             (uiop:subdirectories directory))))
           (asd-directory (asd-file)
             (make-pathname :name nil
                            :type nil
                            :version nil
                            :defaults asd-file))
           (slice-asd-file-p (asd-file)
             (let ((name (pathname-name asd-file)))
               (and (>= (length name) 5)
                    (string= "loom-" name :end2 5)))))
    (let* ((asd-files (sort (collect-asd-files packages-directory)
                            #'string< :key #'namestring))
           (system-names (mapcar #'pathname-name asd-files))
           (slice-directories
             (mapcar #'pathname
                     (remove-duplicates
                      (mapcar (lambda (asd-file)
                                (namestring (asd-directory asd-file)))
                              asd-files)
                      :test #'string=
                      :from-end t)))
           (unique-system-names
             (remove-duplicates system-names :test #'string=))
           (invalid-asd-file (find-if-not #'slice-asd-file-p asd-files)))
      (unless asd-files
        (error "No slice ASDF systems found under ~A." packages-directory))
      (when invalid-asd-file
        (error "Invalid slice ASDF file ~A; expected a loom-*.asd filename."
               (file-namestring invalid-asd-file)))
      (unless (= (length system-names) (length unique-system-names))
        (error "Duplicate slice ASDF system names found under ~A."
               packages-directory))
      (values system-names slice-directories))))

(let* ((script (or *load-truename*
                   (error "*LOAD-TRUENAME* is NIL; run this file as a script")))
       (script-path (truename script))
       (script-directory (make-pathname :name nil
                                        :type nil
                                        :version nil
                                        :defaults script-path))
       (directory (pathname-directory script-directory))
       (root (make-pathname
              :directory (if (rest directory) (butlast directory) directory)
              :name nil
              :type nil
              :version nil
              :defaults script-directory))
       (root-directory (pathname-directory root))
       (parent (make-pathname
                :directory (if (rest root-directory)
                               (butlast root-directory)
                               root-directory)
                :name nil
                :type nil
                :version nil
                :defaults root))
       (packages-directory (merge-pathnames #P"packages/" root))
       (slice-directories nil)
       (sibling-names '("cl-tty-kit"
                        "cl-host-kit"
                        "cl-history-kit"
                        "cl-prolog-kit"
                        "cl-cli"
                        "cl-regex-kit"
                        "cl-boundary-kit"
                        "cl-concurrent-kit"
                        "cl-json-kit"
                        "cl-log-kit"
                        "cl-process-kit"
                        "cl-vcs-kit"
                        "cl-resilience-kit"
                        "cl-deflate-kit"
                        "cl-weave"
                        "cl-date-kit"
                        "cl-codec-kit"
                        "cl-parser-kit"
                        "cl-markdown-kit"
                        "cl-org-kit"))
       (sibling-directories
         (mapcar (lambda (name)
                   (merge-pathnames
                    (format nil "~A/" name)
                    parent))
                 sibling-names))
       (source-registry (sb-ext:posix-getenv "CL_SOURCE_REGISTRY")))
  (multiple-value-setq (*coverage-slice-system-names* slice-directories)
    (%coverage-discover-slice-systems packages-directory))
  (asdf:initialize-source-registry
   `(:source-registry
     (:directory ,root)
     ,@(mapcar (lambda (directory)
                 `(:directory ,directory))
               slice-directories)
     ,@(unless (and source-registry (plusp (length source-registry)))
         (mapcar (lambda (directory)
                   `(:directory ,directory))
                 sibling-directories))
     :inherit-configuration)))

(handler-case
    (sb-ext:with-timeout +coverage-timeout-seconds+
      (asdf:load-system "cl-host-kit")
      (require :sb-cover))
  (sb-ext:timeout ()
    (error "Timed out while loading coverage dependencies.")))

(declaim (optimize sb-cover:store-coverage-data))

(defun loom-source-file-p (file root)
  "Return true when FILE belongs to Loom's source or package trees."
  (let ((pathname (host-kit:ensure-pathname file)))
    (some (lambda (directory)
            (host-kit:pathname-within-p
             pathname
             (merge-pathnames directory root)))
          +coverage-source-directories+)))

(defun %coverage-minimum (name)
  "Return the optional percentage threshold named by environment NAME."
  (let ((value (sb-ext:posix-getenv name)))
    (when (and value (plusp (length value)))
      (let ((minimum
              (with-input-from-string (stream value)
                (let ((*read-eval* nil)
                      (eof (gensym "EOF")))
                  (let ((number (read stream nil eof))
                        (trailing (read stream nil eof)))
                    (if (eq trailing eof) number nil))))))
        (unless (and (realp minimum) (<= 0 minimum 100))
          (error "~A must be a percentage between 0 and 100, got ~S."
                 name value))
        minimum))))

(defun %write-coverage-summary (summary coverage-dir)
  (let ((pathname (merge-pathnames #P"coverage-summary.txt" coverage-dir)))
    (ensure-directories-exist pathname)
    (with-open-file (stream pathname :direction :output :if-exists :supersede)
      (write-string summary stream))))

(defun %coverage-source-pathnames (root)
  (mapcar (lambda (directory)
            (merge-pathnames directory root))
          +coverage-source-directories+))

(let* ((script (or *load-truename*
                   (error "*LOAD-TRUENAME* is NIL; run this file as a script")))
       (root (host-kit:parent-directory-pathname
              (host-kit:pathname-directory-pathname (truename script))))
       (coverage-dir
         (host-kit:ensure-directory-pathname
          (or (host-kit:getenv "LOOM_COVERAGE_DIR")
              (merge-pathnames #P"loom-coverage/"
                               (host-kit:temporary-directory)))))
       (passed-p nil))
  (flet ((progress (message)
           (format *error-output* "~&loom/coverage: ~A~%" message)
           (finish-output *error-output*)))
    (progress "enabling coverage logging")
    (sb-cover:enable-coverage-logging)
    (setf asdf:*compile-file-warnings-behaviour* :warn
          asdf:*compile-file-failure-behaviour* :error)
    (unwind-protect
         (setf passed-p
               (handler-case
                   (sb-ext:with-timeout +coverage-timeout-seconds+
                     (progress "loading loom")
                     (progn
                       (asdf:load-system :loom :force t)
                       (progress "loading slice production systems")
                       (dolist (system-name *coverage-slice-system-names*)
                         (asdf:load-system system-name)))
                     (progress "loading loom/test")
                     (progn
                       (asdf:load-system :loom/test)
                       (progress "loading slice test systems")
                       (dolist (system-name *coverage-slice-system-names*)
                         (asdf:load-system (format nil "~A/test" system-name))))
                     (progress "running tests")
                     (let* ((source-pathnames
                           (%coverage-source-pathnames root))
                            (run-all (%required-function "CL-WEAVE" "RUN-ALL"))
                            (coverage-statistics
                              (%required-function "CL-WEAVE" "COVERAGE-STATISTICS"))
                            (passed
                              (funcall run-all
                                       :reporter :spec
                                       :stream *standard-output*
                                       :pass-with-no-tests nil
                                       :timeout-ms +coverage-test-timeout-ms+
                                       :max-workers 1
                                       :coverage t
                                       :coverage-include-pathnames source-pathnames))
                            (statistics
                              (funcall coverage-statistics
                                       :include-pathnames source-pathnames)))
                       (unless passed
                         (error "cl-weave reported a test failure while collecting coverage."))
                       (let ((expression-covered (getf statistics :expression-covered))
                             (expression-total (getf statistics :expression-total))
                             (branch-covered (getf statistics :branch-covered))
                             (branch-total (getf statistics :branch-total))
                             (expression-minimum (%coverage-minimum
                                                  "LOOM_COVERAGE_MIN_EXPRESSIONS"))
                             (branch-minimum (%coverage-minimum
                                              "LOOM_COVERAGE_MIN_BRANCHES")))
                         (unless (plusp expression-total)
                           (error "Coverage selected no source expressions under ~A."
                                  source-pathnames))
                         (let ((summary
                                 (format nil "COVERAGE-EXPRESSIONS ~D/~D (~,2F%)~%~
                                              COVERAGE-BRANCHES ~D/~D (~,2F%)~%"
                                         expression-covered expression-total
                                         (* 100.0 (/ expression-covered expression-total))
                                         branch-covered branch-total
                                         (if (zerop branch-total)
                                             100.0
                                             (* 100.0 (/ branch-covered branch-total))))))
                           (write-string summary)
                           (%write-coverage-summary summary coverage-dir))
                         (let ((expression-rate
                                 (* 100.0 (/ expression-covered expression-total)))
                               (branch-rate
                                 (if (zerop branch-total)
                                     100.0
                                     (* 100.0 (/ branch-covered branch-total)))))
                           (when (and expression-minimum
                                      (< expression-rate expression-minimum))
                             (error "Expression coverage ~,2F%% is below minimum ~,2F%%."
                                    expression-rate expression-minimum))
                           (when (and branch-minimum
                                      (< branch-rate branch-minimum))
                             (error "Branch coverage ~,2F%% is below minimum ~,2F%%."
                                    branch-rate branch-minimum)))
                         passed)))
                 (sb-ext:timeout ()
                   (format *error-output* "~&loom/test: timed out after ~Ds~%"
                           +coverage-timeout-seconds+)
                   nil)))
      (progress "writing report")
      (sb-cover:report coverage-dir
                       :if-matches (lambda (file)
                                     (loom-source-file-p file root))))
    (let ((index (merge-pathnames #P"cover-index.html" coverage-dir)))
      (unless (probe-file index)
        (error "Coverage report did not produce ~A." index))
      (format t "COVERAGE-REPORT ~A~%" index)
      (progress (format nil "report available at ~A" index)))
    (progress (if passed-p "completed successfully" "completed with failures"))
    (sb-ext:exit :code (if passed-p 0 1))))
