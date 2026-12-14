(in-package #:loom/test)

(defun path-test-catalog () (json-kit:parse "[{\"id\":\"forward-char\",\"name\":\"forward-char\",\"owner\":\"core/buffer\",\"keymap\":\"global\",\"keys\":[{\"keymap\":\"global\",\"sequence\":[{\"modifiers\":[\"control\"],\"key\":\"f\"}]},{\"keymap\":\"global\",\"sequence\":[{\"modifiers\":[\"alt\",\"control\"],\"key\":\"n\"}]}],\"group\":\"test\",\"mutates\":false,\"prompts\":[],\"needs-region\":false,\"external\":[],\"modes\":[\"all\"],\"mx-eligible\":true},{\"id\":\"execute-extended-command\",\"name\":null,\"owner\":\"core/command\",\"keymap\":\"global\",\"keys\":[{\"keymap\":\"global\",\"sequence\":[{\"modifiers\":[\"alt\"],\"key\":\"x\"}]}],\"group\":\"test\",\"mutates\":false,\"prompts\":[\"completion\"],\"needs-region\":false,\"external\":[],\"modes\":[\"all\"],\"mx-eligible\":false},{\"id\":\"replace-string\",\"name\":\"replace-string\",\"owner\":\"feature/search\",\"keymap\":\"global\",\"keys\":[{\"keymap\":\"global\",\"sequence\":[{\"modifiers\":[\"alt\"],\"key\":\"%\"}]}],\"group\":\"test\",\"mutates\":false,\"prompts\":[\"free-string\",\"free-string\",\"completion\",\"yes-no\",\"numeric\"],\"needs-region\":false,\"external\":[],\"modes\":[\"all\"],\"mx-eligible\":true},{\"id\":\"delete-char\",\"name\":\"delete-char\",\"owner\":\"core/buffer\",\"keymap\":\"global\",\"keys\":[{\"keymap\":\"global\",\"sequence\":[{\"modifiers\":[],\"key\":\"delete\"}]}],\"group\":\"test\",\"mutates\":true,\"prompts\":[],\"needs-region\":false,\"external\":[],\"modes\":[\"all\"],\"mx-eligible\":true},{\"id\":\"kill-region\",\"name\":\"kill-region\",\"owner\":\"feature/kill-ring\",\"keymap\":\"global\",\"keys\":[{\"keymap\":\"global\",\"sequence\":[{\"modifiers\":[\"control\"],\"key\":\"w\"}]}],\"group\":\"test\",\"mutates\":true,\"prompts\":[],\"needs-region\":true,\"external\":[],\"modes\":[\"all\"],\"mx-eligible\":true},{\"id\":\"pipe-command\",\"name\":\"pipe-command\",\"owner\":\"feature/shell\",\"keymap\":\"global\",\"keys\":[],\"group\":\"test\",\"mutates\":false,\"prompts\":[],\"needs-region\":false,\"external\":[\"shell\",\"sample-tool\"],\"modes\":[\"all\"],\"mx-eligible\":true},{\"id\":\"goto-line\",\"name\":\"goto-line\",\"owner\":\"core/command\",\"keymap\":\"global\",\"keys\":[],\"group\":\"test\",\"mutates\":false,\"prompts\":[],\"needs-region\":false,\"external\":[],\"modes\":[\"all\"],\"mx-eligible\":true},{\"id\":\"keyboard-quit\",\"name\":\"keyboard-quit\",\"owner\":\"core/command\",\"keymap\":\"global\",\"keys\":[],\"group\":\"test\",\"mutates\":false,\"prompts\":[],\"needs-region\":false,\"external\":[],\"modes\":[\"all\"],\"mx-eligible\":true},{\"id\":\"load-session\",\"name\":\"load-session\",\"owner\":\"core/command\",\"keymap\":\"global\",\"keys\":[],\"group\":\"test\",\"mutates\":false,\"prompts\":[],\"needs-region\":false,\"external\":[],\"modes\":[\"all\"],\"mx-eligible\":true},{\"id\":\"new-workspace\",\"name\":\"new-workspace\",\"owner\":\"core/command\",\"keymap\":\"global\",\"keys\":[],\"group\":\"test\",\"mutates\":false,\"prompts\":[],\"needs-region\":false,\"external\":[],\"modes\":[\"all\"],\"mx-eligible\":true},{\"id\":\"save-buffer\",\"name\":\"save-buffer\",\"owner\":\"core/command\",\"keymap\":\"global\",\"keys\":[],\"group\":\"test\",\"mutates\":false,\"prompts\":[],\"needs-region\":false,\"external\":[],\"modes\":[\"all\"],\"mx-eligible\":true},{\"id\":\"save-buffers-kill-terminal\",\"name\":\"save-buffers-kill-terminal\",\"owner\":\"core/command\",\"keymap\":\"global\",\"keys\":[],\"group\":\"test\",\"mutates\":false,\"prompts\":[],\"needs-region\":false,\"external\":[],\"modes\":[\"all\"],\"mx-eligible\":true},{\"id\":\"save-session\",\"name\":\"save-session\",\"owner\":\"core/command\",\"keymap\":\"global\",\"keys\":[],\"group\":\"test\",\"mutates\":false,\"prompts\":[],\"needs-region\":false,\"external\":[],\"modes\":[\"all\"],\"mx-eligible\":true},{\"id\":\"split-window-below\",\"name\":\"split-window-below\",\"owner\":\"core/command\",\"keymap\":\"global\",\"keys\":[],\"group\":\"test\",\"mutates\":false,\"prompts\":[],\"needs-region\":false,\"external\":[],\"modes\":[\"all\"],\"mx-eligible\":true},{\"id\":\"suspend-frame\",\"name\":\"suspend-frame\",\"owner\":\"core/command\",\"keymap\":\"global\",\"keys\":[],\"group\":\"test\",\"mutates\":false,\"prompts\":[],\"needs-region\":false,\"external\":[],\"modes\":[\"all\"],\"mx-eligible\":true},{\"id\":\"switch-workspace\",\"name\":\"switch-workspace\",\"owner\":\"core/command\",\"keymap\":\"global\",\"keys\":[],\"group\":\"test\",\"mutates\":false,\"prompts\":[],\"needs-region\":false,\"external\":[],\"modes\":[\"all\"],\"mx-eligible\":true},{\"id\":\"undo\",\"name\":\"undo\",\"owner\":\"core/command\",\"keymap\":\"global\",\"keys\":[],\"group\":\"test\",\"mutates\":false,\"prompts\":[],\"needs-region\":false,\"external\":[],\"modes\":[\"all\"],\"mx-eligible\":true}]" :array-type :list))

(progn
  (eval-when (:compile-toplevel :load-toplevel :execute) (require :sb-md5))
  (defun path-test-find (paths id)
    (find id paths :key (lambda (path) (gethash "id" path)) :test (function equal)))
  (defun path-test-digest (paths)
    (coerce (sb-md5:md5sum-string
             (loom/path-prolog::json-signature
              (sort paths (function string<) :key (lambda (path) (gethash "id" path)))))
            (quote list)))
  (describe "legacy catalog variants"
            (it "keeps every field when catalog and keys are reordered"
                (let* ((catalog (path-test-catalog))
                       (expected (path-test-digest (loom/path-prolog::generate-paths catalog))))
                  (dolist (row catalog) (setf (gethash "keys" row) (reverse (gethash "keys" row))))
                  (expect (path-test-digest (loom/path-prolog::generate-paths (reverse catalog)))
                          :to-equal expected)))
            (it "uses owner instead of command id for the lane"
                (let* ((catalog (path-test-catalog))
                       (row (json-kit:parse (json-kit:stringify (first catalog)) :array-type :list)))
                  (setf (gethash "id" row) "git-status" (gethash "name" row) "git-status"
                        (gethash "owner" row) "feature/search" (gethash "keys" row) nil)
                  (expect (gethash "lane" (path-test-find (loom/path-prolog::generate-paths (cons row catalog))
                                                          "r1:git-status:mx")) :to-equal "W3-6")
                  (setf (gethash "id" row) "future-command" (gethash "owner" row) "feature/files")
                  (expect (gethash "lane" (path-test-find (loom/path-prolog::generate-paths (cons row catalog))
                                                          "r1:future-command:mx")) :to-equal "W3-3")))
            (it "does not generate mutation paths for session restore"
                (let* ((catalog (path-test-catalog))
                       (row (find "load-session" catalog :key (lambda (x) (gethash "id" x)) :test (function equal))))
                  (setf (gethash "mutates" row) t)
                  (expect (some (lambda (p) (uiop:string-prefix-p "r3:load-session:" (gethash "id" p)))
                                (loom/path-prolog::generate-paths catalog)) :to-equal nil)))
            (it "rejects key steps without modifiers"
                (let* ((catalog (path-test-catalog))
                       (step (first (gethash "sequence" (first (gethash "keys" (first catalog)))))))
                  (remhash "modifiers" step)
                  (signals error (loom/path-prolog::generate-paths catalog))))
            (it "reports invalid catalog fields and entries"
                (flet ((message (catalog)
                                (handler-case (progn (loom/path-prolog::generate-paths catalog) "")
                                  (error (condition) (princ-to-string condition)))))
                  (let ((catalog (path-test-catalog)))
                    (remhash "keys" (first catalog))
                    (expect (not (null (search "missing fields: keys" (message catalog)))) :to-equal t))
                  (let ((catalog (path-test-catalog)))
                    (remhash "id" (first catalog))
                    (expect (not (null (search "missing fields: id" (message catalog)))) :to-equal t))
                  (let ((catalog (path-test-catalog)))
                    (setf (gethash "keys" (first catalog)) nil
                          (gethash "mx-eligible" (first catalog)) json-kit:+json-false+)
                    (expect (not (null (search "no key or M-x entry" (message catalog)))) :to-equal t))
                  (let ((catalog (path-test-catalog)))
                    (expect (not (null (search "missing commands required by fixed paths"
                                               (message (remove "save-buffer" catalog
                                                                :key (lambda (x) (gethash "id" x))
                                                                :test (function equal)))))) :to-equal t))
                  (let ((catalog (path-test-catalog)))
                    (setf (gethash "prompts" (first catalog)) (list "future-prompt"))
                    (expect (not (null (search "unknown prompt kinds" (message catalog)))) :to-equal t))
                  (let ((catalog (path-test-catalog)))
                    (setf (gethash "owner" (first catalog)) "future/slice")
                    (expect (not (null (search "unknown owner slice" (message catalog)))) :to-equal t))
                  (let ((catalog (path-test-catalog)))
                    (expect (not (null (search "duplicate command ID" (message (cons (first catalog) catalog)))))
                            :to-equal t))
                  (let* ((catalog (path-test-catalog)) (key (first (gethash "keys" (first catalog)))))
                    (setf (gethash "sequence" key) nil)
                    (expect (not (null (search "sequence must be a non-empty list" (message catalog)))) :to-equal t))))
            (it "preserves the complete owner to lane registry"
                (expect (coerce (sb-md5:md5sum-string
                                 (loom/path-prolog::json-signature
                                  (json-kit:parse loom/path-prolog::*lanes-json* :array-type :list)))
                                (quote list))
                        :to-equal (quote (214 179 177 82 160 92 242 61 107 118 199 69 22 157 150 36))))
            (it "matches language routes when a markup comment command is added"
                (let* ((catalog (path-test-catalog))
                       (row (json-kit:parse (json-kit:stringify (first catalog)) :array-type :list))
                       (key (first (gethash "keys" row)))
                       (step (first (gethash "sequence" key))))
                  (setf (gethash "id" row) "comment-line" (gethash "name" row) "comment-line"
                        (gethash "owner" row) "feature/lang-markup" (gethash "keys" row) (list key)
                        (gethash "mx-eligible" row) json-kit:+json-false+
                        (gethash "key" step) ";" (gethash "modifiers" step) (list "alt"))
                  (let ((paths (loom/path-prolog::generate-paths (cons row catalog))))
                    (expect (length paths) :to-equal 190)
                    (expect (path-test-digest paths)
                            :to-equal (quote (183 238 195 225 169 50 15 86 221 93 120 137 1 195 11 176)))))))
  (describe
   "legacy path generation contracts"
   (it "matches every field of the Python fixture paths"
       (let ((paths (loom/path-prolog::generate-paths (path-test-catalog))))
         (expect (length paths) :to-equal 189)
         (expect (path-test-digest paths)
                 :to-equal (quote (160 29 153 14 127 215 32 190 241 141 33 95 37 60 1 101)))))
   (it "matches every field of all structural mode routes"
       (let ((catalog (path-test-catalog)))
         (dolist (id (quote ("forward-slurp-sexp" "forward-barf-sexp" "backward-slurp-sexp"
                                                  "backward-barf-sexp" "wrap-round" "splice-sexp" "raise-sexp")))
           (let ((row (json-kit:parse (json-kit:stringify (first catalog)) :array-type :list)))
             (setf (gethash "id" row) id (gethash "name" row) id
                   (gethash "owner" row) "feature/lisp-structure"
                   (gethash "keymap" row) "lisp-mode-local" (gethash "keys" row) nil
                   (gethash "modes" row) (list "common-lisp" "emacs-lisp")
                   (gethash "mutates" row) t)
             (push row catalog)))
         (let ((paths (loom/path-prolog::generate-paths catalog)))
           (expect (length paths) :to-equal 259)
           (expect (path-test-digest paths)
                   :to-equal (quote (206 24 121 5 225 9 242 37 71 218 188 96 143 240 98 6))))))
   (it "matches character prompt additions"
       (let* ((catalog (path-test-catalog))
              (row (find "replace-string" catalog :key (lambda (x) (gethash "id" x)) :test (function equal))))
         (setf (gethash "prompts" row) (append (gethash "prompts" row) (list "char")))
         (let ((paths (loom/path-prolog::generate-paths catalog)))
           (expect (length paths) :to-equal 192)
           (expect (path-test-digest paths)
                   :to-equal (quote (113 157 238 144 249 136 33 61 250 170 224 92 49 225 86 191))))))
   (it "matches mutation exclusions for restore and keyboard macros"
       (let* ((catalog (path-test-catalog))
              (restore (find "load-session" catalog :key (lambda (x) (gethash "id" x)) :test (function equal)))
              (row (json-kit:parse (json-kit:stringify (first catalog)) :array-type :list)))
         (setf (gethash "mutates" restore) t
               (gethash "id" row) "call-last-kbd-macro" (gethash "name" row) "call-last-kbd-macro"
               (gethash "owner" row) "feature/keyboard-macro" (gethash "mutates" row) t
               (gethash "keys" row) (json-kit:parse "[{\"keymap\":\"global\",\"sequence\":[{\"modifiers\":[\"control\"],\"key\":\"x\"}]},{\"keymap\":\"global\",\"sequence\":[{\"modifiers\":[],\"key\":\"e\"}]}]" :array-type :list))
         (let ((paths (loom/path-prolog::generate-paths (cons row catalog))))
           (expect (length paths) :to-equal 198)
           (expect (path-test-digest paths)
                   :to-equal (quote (240 6 141 75 145 209 135 132 72 236 95 89 28 61 135 234))))))))
(describe "path rulebase generation"
  (it "generates each rule and preserves the path fields"
    (let ((paths (loom/path-prolog::generate-paths (path-test-catalog))))
      (expect (length paths) :to-equal 189)
      (loop for (rule count) in (quote (("r1" 58) ("r2" 34) ("r3" 14) ("r4" 2)
                                       ("r5" 10) ("r6" 59) ("r7" 7) ("r8" 4) ("r9" 1)))
            do (expect (count rule paths :key (lambda (item) (gethash "rule" item))
                              :test (function equal))
                       :to-equal count))
      (expect (gethash "entry" (path-test-find paths "r1:delete-char:mx")) :to-equal "mx")
      (expect (gethash "entry" (path-test-find paths "r3:delete-char:macro-replay")) :to-equal "macro")
      (expect (gethash "outcome" (path-test-find paths "r4:kill-region:region-absent"))
              :to-equal "command handles missing region")
      (expect (gethash "observe" (path-test-find paths "r5:pipe-command:shell:missing"))
              :to-equal (list "external_state"))))
  (it "rejects missing fields and duplicate command ids"
    (let ((catalog (path-test-catalog)))
      (remhash "keys" (first catalog))
      (signals error (loom/path-prolog::generate-paths catalog)))
    (let ((catalog (path-test-catalog)))
      (remhash "id" (first catalog))
      (signals error (loom/path-prolog::generate-paths catalog)))
    (let ((catalog (path-test-catalog)))
      (signals error (loom/path-prolog::generate-paths (cons (first catalog) catalog)))))
  (it "rejects missing entries and fixed commands"
    (let* ((catalog (path-test-catalog))
           (row (find "forward-char" catalog :key (lambda (item) (gethash "id" item)) :test (function equal))))
      (setf (gethash "keys" row) nil (gethash "mx-eligible" row) json-kit:+json-false+)
      (signals error (loom/path-prolog::generate-paths catalog)))
    (let ((catalog (path-test-catalog)))
      (signals error (loom/path-prolog::generate-paths
                      (remove "save-buffer" catalog :key (lambda (item) (gethash "id" item))
                              :test (function equal))))))
  (it "rejects unknown prompts, owners and invalid key sequences"
    (let ((catalog (path-test-catalog)))
      (setf (gethash "prompts" (first catalog)) (list "future-prompt"))
      (signals error (loom/path-prolog::generate-paths catalog)))
    (let ((catalog (path-test-catalog)))
      (setf (gethash "owner" (first catalog)) "future/slice")
      (signals error (loom/path-prolog::generate-paths catalog)))
    (let* ((catalog (path-test-catalog)) (key (first (gethash "keys" (first catalog)))))
      (setf (gethash "sequence" key) nil)
      (signals error (loom/path-prolog::generate-paths catalog))))
  (it "uses the canonical command id and stable key ordering"
    (let* ((catalog (path-test-catalog))
           (row (first catalog))
           (original (loom/path-prolog::generate-paths catalog)))
      (setf (gethash "keys" row) (reverse (gethash "keys" row)))
      (let ((reversed (loom/path-prolog::generate-paths (reverse catalog))))
        (expect (mapcar (lambda (item) (gethash "id" item)) reversed)
                :to-equal (mapcar (lambda (item) (gethash "id" item)) original)))))
  (it "preserves the fixed language, restart, external and daily routes"
    (let ((paths (loom/path-prolog::generate-paths (path-test-catalog))))
      (dolist (id (list "r1:lang-lisp:mode-assignment" "r5:lsp-server-request:configuration"
                        "r8:session" "r9:daily"))
        (expect (not (null (path-test-find paths id))) :to-equal t))))
  (it "normalizes Unicode keys and percent encodes UTF-8"
    (let* ((key (json-kit:parse "{\"keymap\":\"global\",\"sequence\":[{\"key\":\"é\",\"modifiers\":[\"control\",\"alt\"]}]}" :array-type :list))
           (signature (loom/path-prolog::json-signature (loom/path-prolog::normalized-key key))))
      (expect signature :to-equal "{\"keymap\":\"global\",\"sequence\":[{\"key\":\"\\u00e9\",\"modifiers\":[\"alt\",\"control\"]}]}")
      (expect (loom/path-prolog::percent-encode "x y/é") :to-equal "x%20y%2F%C3%A9")
      (expect (loom/path-prolog::json-signature (string (code-char 27))) :to-equal "\"\\u001b\"")
      (expect (loom/path-prolog::json-signature "\\u00AB") :to-equal "\"\\\\u00AB\"")
      (expect (loom/path-prolog::json-signature "😀") :to-equal "\"\\ud83d\\ude00\"")))
  (it "rejects duplicate normalized keys and repeated modifiers"
    (let* ((catalog (path-test-catalog)) (row (first catalog)))
      (setf (gethash "keys" row) (list (first (gethash "keys" row)) (first (gethash "keys" row))))
      (signals error (loom/path-prolog::generate-paths catalog)))
    (let* ((catalog (path-test-catalog)) (row (first catalog))
           (step (first (gethash "sequence" (first (gethash "keys" row))))))
      (setf (gethash "modifiers" step) (list "control" "control"))
      (signals error (loom/path-prolog::generate-paths catalog))))
  (it "uses only the three character prompt outcomes"
    (let* ((catalog (path-test-catalog)) (row (first catalog)))
      (setf (gethash "prompts" row) (list "char"))
      (let ((paths (loom/path-prolog::generate-paths catalog)))
        (dolist (outcome (list "accept" "cancel" "invalid"))
          (expect (not (null (path-test-find paths (format nil "r2:forward-char:prompt-1:char:~A" outcome))))
                  :to-equal t))
        (expect (path-test-find paths "r2:forward-char:prompt-1:char:history") :to-equal nil))))
  (it "does not generate recursive macro replay"
    (let* ((catalog (path-test-catalog))
           (row (json-kit:parse (json-kit:stringify (first catalog)) :array-type :list)))
      (setf (gethash "id" row) "call-last-kbd-macro"
            (gethash "name" row) "call-last-kbd-macro"
            (gethash "keys" row) nil
            (gethash "mutates" row) t)
      (let ((paths (loom/path-prolog::generate-paths (cons row catalog))))
        (expect (path-test-find paths "r3:call-last-kbd-macro:macro-replay") :to-equal nil)
        (expect (not (null (path-test-find paths "r3:call-last-kbd-macro:effect"))) :to-equal t))))
  (it "retains both structural mode routes and checks their modes"
    (let* ((catalog (path-test-catalog))
           (row (json-kit:parse (json-kit:stringify (first catalog)) :array-type :list)))
      (setf (gethash "id" row) "forward-slurp-sexp" (gethash "name" row) "forward-slurp-sexp"
            (gethash "owner" row) "feature/lisp-structure" (gethash "keymap" row) "lisp-mode-local"
            (gethash "keys" row) nil (gethash "modes" row) (list "common-lisp" "emacs-lisp")
            (gethash "mx-eligible" row) json-kit:+json-false+)
      (let ((paths (loom/path-prolog::generate-paths (cons row catalog))))
        (expect (not (null (path-test-find paths "r1:lang-lisp:structural-forward-slurp-sexp-cl"))) :to-equal t)
        (expect (not (null (path-test-find paths "r1:lang-lisp:structural-forward-slurp-sexp-el"))) :to-equal t))
      (setf (gethash "modes" row) (list "common-lisp"))
      (signals error (loom/path-prolog::generate-paths (cons row catalog)))))
  (it "accepts a space key and encodes its signature"
    (let* ((catalog (path-test-catalog)) (row (first catalog))
           (step (first (gethash "sequence" (first (gethash "keys" row))))))
      (setf (gethash "key" step) " ")
      (expect (not (null (path-test-find (loom/path-prolog::generate-paths catalog)
               "r1:forward-char:key:%7B%22keymap%22%3A%22global%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22%20%22%2C%22modifiers%22%3A%5B%22control%22%5D%7D%5D%7D")))
              :to-equal t)))
  (it "uses the id and observes the cursor for exchange-point-and-mark"
  (let* ((catalog (path-test-catalog))
         (row (json-kit:parse (json-kit:stringify (first catalog)) :array-type :list)))
    (setf (gethash "id" row) "exchange-point-and-mark" (gethash "name" row) "different-name"
          (gethash "keys" row) (list (first (gethash "keys" row))) (gethash "owner" row) "core/buffer")
    (let* ((paths (loom/path-prolog::generate-paths (cons row catalog)))
           (matches (remove-if-not (lambda (p) (uiop:string-prefix-p "r1:exchange-point-and-mark:" (gethash "id" p))) paths))
           (path (path-test-find paths "r1:exchange-point-and-mark:mx")))
      (expect (length matches) :to-equal 2)
      (expect (gethash "commands" path) :to-equal (list "exchange-point-and-mark"))
      (dolist (item matches)
        (expect (gethash "observe" item) :to-equal (list "cursor"))))))
  (it "handles catalogs with no prompt, mutation, region or external facts"
    (let ((catalog (path-test-catalog)))
      (dolist (row catalog)
        (setf (gethash "prompts" row) nil
              (gethash "mutates" row) json-kit:+json-false+
              (gethash "needs-region" row) json-kit:+json-false+
              (gethash "external" row) nil))
      (let ((paths (loom/path-prolog::generate-paths catalog)))
        (dolist (rule (list "r2" "r3" "r4"))
          (expect (count rule paths :key (lambda (item) (gethash "rule" item))
                         :test (function equal)) :to-equal 0))
        (expect (not (null paths)) :to-equal t)))))
(describe "path rulebase key shadows"
  (it "finds a local key hiding a global key"
    (let ((catalog (json-kit:parse "[{\"id\":\"global\",\"keys\":[{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[]}]}]},{\"id\":\"local\",\"keys\":[{\"keymap\":\"mode\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[]}]}]}]" :array-type :list)))
      (expect (mapcar (lambda (row) (subseq row 0 3))
                      (loom/path-prolog::shadowed-bindings catalog))
              :to-equal (list (list "local" "global" "mode")))))
  (it "keeps the current catalog within the expected shadow list"
    (expect (loom/path-prolog::unexpected-shadowed-bindings
             (json-kit:parse (loom/core/command:command-catalog-json) :array-type :list))
            :to-equal nil)))