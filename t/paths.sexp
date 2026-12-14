((:id "r9:daily"
  :commands ("list-recoverable-files" "recover-list-visit"
             "project-find-file" "indent-for-tab-command" "forward-slurp-sexp"
             "comment-line" "newline" "save-buffer" "back-to-indentation"
             "delete-horizontal-space" "eval-expression" "toggle-file-tree"
             "file-tree-select-next" "lsp-start" "lsp-completion-at-point"
             "lsp-find-definition" "lsp-stop" "list-buffers"
             "save-buffers-kill-terminal" "search-query-replace"
             "save-some-buffers")
  :rule :r9
  :lane "T9"
  :entry "daily"
  :state "one scratch HOME shared by loom processes started in turn"
  :outcome "every scene of the day shows its expected effect"
  :observe (:screen_text :cursor :cell_attrs :file_bytes :external_state)
  :scenario "r9/daily") (:id "r6:v03-u4:empty-home" :commands () :rule :r6 :lane "S3-U4" :entry "startup" :state "empty home" :outcome "read-only startup screen appears" :observe (:screen_text) :scenario "v03_u4_empty_home") (:id "r8:v03-sess:literal" :commands ("find-file" "save-buffers-kill-terminal") :rule :r8 :lane "S3-SESS" :entry "new-process" :state "literal filename" :outcome "file contents restore" :observe (:screen_text :external_state) :scenario "v03_sess_literal_filename") (:id "r8:v03-sess:unreadable" :commands ("find-file" "split-window-below" "other-window" "save-buffers-kill-terminal") :rule :r8 :lane "S3-SESS" :entry "new-process" :state "unreadable file" :outcome "other files and layout restore" :observe (:screen_text :external_state) :scenario "v03_sess_unreadable") (:id "r8:v03-sess:scratch" :commands ("find-file" "split-window-below" "save-buffers-kill-terminal") :rule :r8 :lane "S3-SESS" :entry "new-process" :state "scratch and file windows" :outcome "scratch window remains" :observe (:screen_text :external_state) :scenario "v03_sess_scratch_window")
 (:id "r6:v03-u2:syntax-color" :commands () :rule :r6 :lane "S3-U2" :entry "open-lisp-file" :state "terminal color capabilities" :outcome "syntax uses the selected palette and color depth" :observe (:pty_output) :scenario "v03_u2_syntax_color")
 (:id "r6:v03-probe:late-split" :commands () :rule :r6 :lane "S3-U2" :entry "startup" :state "late split OSC 11 response" :outcome "response bytes do not change the buffer" :observe (:screen_text) :scenario "v03_probe_late_split")
 (:id "r6:v03-cc:display" :commands ("move-end-of-line") :rule :r6 :lane "S3-CC" :entry "open-file" :state "line contains ESC" :outcome "control character is visible and cursor uses display width" :observe (:screen_text :cursor :file_bytes) :scenario "v03_cc_display")
 (:id "r6:v03-p1:branch-width" :commands () :rule :r6 :lane "S3-P1" :entry "open-file" :state "Git file and terminal width" :outcome "branch appears at 80 columns and drops at 40" :observe (:screen_text) :scenario "v03_p1_branch_and_width")
 (:id "r6:v03-p1:file-format" :commands () :rule :r6 :lane "S3-P1" :entry "open-file" :state "CRLF and LF files" :outcome "only CRLF is displayed" :observe (:screen_text) :scenario "v03_p1_file_format")
 (:id "r6:v03-p1:no-git" :commands () :rule :r6 :lane "S3-P1" :entry "open-file" :state "outside a repository or Git unavailable" :outcome "no branch is displayed" :observe (:screen_text) :scenario "v03_p1_no_git")
 (:id "r6:v03-p3:find-file-selection" :commands ("find-file") :rule :r6 :lane "S3-P3" :entry "find-file" :state "existing candidate matches a prefix" :outcome "RET opens selected candidate" :observe (:screen_text) :scenario "v03_p3_find_file_selection")
 (:id "r6:v03-p3:find-file-literal" :commands ("find-file") :rule :r6 :lane "S3-P3" :entry "find-file" :state "existing candidate matches a prefix" :outcome "M-RET opens the literal input" :observe (:screen_text) :scenario "v03_p3_find_file_literal")
 (:id "r6:v03-p3:mx-palette" :commands ("execute-extended-command" "find-file") :rule :r6 :lane "S3-P3" :entry "M-x" :state "matching commands" :outcome "palette shows annotation and selected command runs" :observe (:screen_text) :scenario "v03_p3_mx_palette")
 (:id "r6:v03-p3:no-candidate" :commands ("find-file") :rule :r6 :lane "S3-P3" :entry "C-x C-f" :state "no matching candidate" :outcome "literal input opens" :observe (:screen_text) :scenario "v03_p3_no_candidate")
 (:id "r6:v03-p3:buffer-annotation" :commands ("switch-to-buffer") :rule :r6 :lane "S3-P3" :entry "C-x b" :state "modified file buffer" :outcome "annotation shows modified mark and path" :observe (:screen_text) :scenario "v03_p3_buffer_annotation")
 (:id "r6:v03-p3:exact-history" :commands ("execute-extended-command" "yank") :rule :r6 :lane "S3-P3" :entry "M-x" :state "exact completion and history" :outcome "exact command runs and history recalls input" :observe (:screen_text) :scenario "v03_p3_exact_and_history")
 (:id "r6:v03-p4:diagnostics-hover" :commands ("lsp-start" "lsp-hover-at-point" "lsp-completion-at-point" "save-buffer" "lsp-stop") :rule :r6 :lane "S3-P4" :entry "lsp-start" :state "server publishes error and warning" :outcome "diagnostics and hover appear inline" :observe (:screen_text :pty_output :external_state) :scenario "v03_p4_diagnostics_hover")
 (:id "r6:v03-p4:ansi-underline" :commands ("lsp-start" "lsp-stop") :rule :r6 :lane "S3-P4" :entry "lsp-start" :state "non-RGB terminal and diagnostic" :outcome "ordinary underline is used" :observe (:screen_text :pty_output) :scenario "v03_p4_ansi_underline"))
