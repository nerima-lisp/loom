(in-package #:loom/test)

(describe "startup screen source injection"
          (it "uses the supplied data without consulting the filesystem"
              (%with-minibuffer-state (minibuffer "")
                                      (declare (ignore minibuffer))
                                      (let* ((seen nil)
                                             (loom/feature/startup-screen::*startup-screen-source*
                                              (lambda (recent counter)
                                                (declare (ignore counter))
                                                (setf seen (copy-list recent))
                                                (values (list #P"/project/")
                                                        2
                                                        t))))
                                        (setf (loom/core/editor-session:editor-state-recent-files
                                               *editor-state*) (loop for i below 12
                                                                     collect (format
                                                                              nil
                                                                              "/file~D"
                                                                              i)))
                                        (let* ((buffer
                                                (loom/feature/startup-screen:startup-screen))
                                               (text
                                                (loom/core/buffer:buffer-text
                                                 buffer)))
                                          (expect (length seen) :to-equal 10)
                                          (expect
                                           (loom/core/buffer:buffer-read-only-p
                                            buffer)
                                           :to-be
                                           t)
                                          (expect
                                           (not
                                            (null
                                             (search "2 recoverable file(s)"
                                                     text)))
                                           :to-be
                                           t)
                                          (expect
                                           (not
                                            (null
                                             (search "Project: /project/" text)))
                                           :to-be
                                           t)
                                          (expect
                                           (not
                                            (null
                                             (search "Previous session" text)))
                                           :to-be
                                           t)
                                          (expect (search "/file10" text)
                                                  :to-be
                                                  nil))))))
