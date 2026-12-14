((:id "r1:git-status:mx"
  :commands (:git-status)
  :rule :r1
  :entry "mx"
  :state "temporary Git repository with a tracked file"
  :outcome "M-x displays the real Git status"
  :observe (:screen_text)
  :scenario "git/real-git-status-success"
  :lane "W3-11")
(:id "r1:git-diff:mx"
  :commands (:git-diff)
  :rule :r1
  :entry "mx"
  :state "temporary Git repository with a working-tree edit"
  :outcome "M-x displays the real unstaged diff"
  :observe (:screen_text)
  :scenario "git/real-git-diff-success"
  :lane "W3-11")
(:id "r1:git-stage-file:mx"
  :commands (:git-stage-file)
  :rule :r1
  :entry "mx"
  :state "temporary Git repository with an unstaged edit"
  :outcome "M-x stages the file in the real index"
  :observe (:external_state :screen_text)
  :scenario "git/real-git-stage-success"
  :lane "W3-11")
(:id "r1:git-diff-staged:mx"
  :commands (:git-diff-staged)
  :rule :r1
  :entry "mx"
  :state "temporary Git repository with a staged edit"
  :outcome "M-x displays the real staged diff"
  :observe (:screen_text)
  :scenario "git/real-git-diff-staged-success"
  :lane "W3-11")
(:id "r1:git-unstage-file:mx"
  :commands (:git-unstage-file)
  :rule :r1
  :entry "mx"
  :state "temporary Git repository with a staged edit"
  :outcome "M-x removes the edit from the real index"
  :observe (:external_state :screen_text)
  :scenario "git/real-git-unstage-success"
  :lane "W3-11")
(:id "r1:git-status:key:%7B%22keymap%22%3A%22global%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22x%22%2C%22modifiers%22%3A%5B%22control%22%5D%7D%2C%7B%22key%22%3A%22g%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D"
  :commands (:git-status)
  :rule :r1
  :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"g\",\"modifiers\":[]}]}"
  :state "temporary Git repository with a newly created untracked file"
  :outcome "C-x g refreshes status to display the new file"
  :observe (:screen_text)
  :scenario "git/real-git-status-success"
  :lane "W3-11")
(:id "r5:git-status:git:success"
  :commands (:git-status)
  :rule :r5
  :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"g\",\"modifiers\":[]}]}"
  :state "temporary Git repository"
  :outcome "success"
  :observe (:screen_text)
  :scenario "git/real-git-status-success"
  :lane "W3-11")
(:id "r5:git-status:git:missing"
  :commands (:git-status)
  :rule :r5
  :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"g\",\"modifiers\":[]}]}"
  :state "temporary Git repository without Git on PATH"
  :outcome "missing"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/real-git-status-missing"
  :lane "W3-11")
(:id "r5:git-status:git:nonzero"
  :commands (:git-status)
  :rule :r5
  :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"g\",\"modifiers\":[]}]}"
  :state "temporary Git repository with a real Git error route"
  :outcome "nonzero"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/real-git-status-nonzero"
  :lane "W3-11")
(:id "r5:git-status:git:interrupted"
  :commands (:git-status)
  :rule :r5
  :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"g\",\"modifiers\":[]}]}"
  :state "temporary Git repository with a terminating Git wrapper"
  :outcome "interrupted"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/real-git-status-interrupted"
  :lane "W3-11")
(:id "r5:git-diff:git:success"
  :commands (:git-diff)
  :rule :r5
  :entry "mx"
  :state "temporary Git repository"
  :outcome "success"
  :observe (:screen_text)
  :scenario "git/real-git-diff-success"
  :lane "W3-11")
(:id "r5:git-diff:git:missing"
  :commands (:git-diff)
  :rule :r5
  :entry "mx"
  :state "temporary Git repository without Git on PATH"
  :outcome "missing"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/real-git-diff-missing"
  :lane "W3-11")
(:id "r5:git-diff:git:nonzero"
  :commands (:git-diff)
  :rule :r5
  :entry "mx"
  :state "temporary Git repository with a real Git error route"
  :outcome "nonzero"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/real-git-diff-nonzero"
  :lane "W3-11")
(:id "r5:git-diff:git:interrupted"
  :commands (:git-diff)
  :rule :r5
  :entry "mx"
  :state "temporary Git repository with a terminating Git wrapper"
  :outcome "interrupted"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/real-git-diff-interrupted"
  :lane "W3-11")
(:id "r5:git-stage-file:git:success"
  :commands (:git-stage-file)
  :rule :r5
  :entry "mx"
  :state "temporary Git repository"
  :outcome "success"
  :observe (:external_state :screen_text)
  :scenario "git/real-git-stage-success"
  :lane "W3-11")
(:id "r5:git-stage-file:git:missing"
  :commands (:git-stage-file)
  :rule :r5
  :entry "mx"
  :state "temporary Git repository without Git on PATH"
  :outcome "missing"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/real-git-stage-file-missing"
  :lane "W3-11")
(:id "r5:git-stage-file:git:nonzero"
  :commands (:git-stage-file)
  :rule :r5
  :entry "mx"
  :state "temporary Git repository with a real Git error route"
  :outcome "nonzero"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/real-git-stage-file-nonzero"
  :lane "W3-11")
(:id "r5:git-stage-file:git:interrupted"
  :commands (:git-stage-file)
  :rule :r5
  :entry "mx"
  :state "temporary Git repository with a terminating Git wrapper"
  :outcome "interrupted"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/real-git-stage-file-interrupted"
  :lane "W3-11")
(:id "r5:git-diff-staged:git:success"
  :commands (:git-diff-staged)
  :rule :r5
  :entry "mx"
  :state "temporary Git repository"
  :outcome "success"
  :observe (:screen_text)
  :scenario "git/real-git-diff-staged-success"
  :lane "W3-11")
(:id "r5:git-diff-staged:git:missing"
  :commands (:git-diff-staged)
  :rule :r5
  :entry "mx"
  :state "temporary Git repository without Git on PATH"
  :outcome "missing"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/real-git-diff-staged-missing"
  :lane "W3-11")
(:id "r5:git-diff-staged:git:nonzero"
  :commands (:git-diff-staged)
  :rule :r5
  :entry "mx"
  :state "temporary Git repository with a real Git error route"
  :outcome "nonzero"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/real-git-diff-staged-nonzero"
  :lane "W3-11")
(:id "r5:git-diff-staged:git:interrupted"
  :commands (:git-diff-staged)
  :rule :r5
  :entry "mx"
  :state "temporary Git repository with a terminating Git wrapper"
  :outcome "interrupted"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/real-git-diff-staged-interrupted"
  :lane "W3-11")
(:id "r5:git-unstage-file:git:success"
  :commands (:git-unstage-file)
  :rule :r5
  :entry "mx"
  :state "temporary Git repository"
  :outcome "success"
  :observe (:external_state :screen_text)
  :scenario "git/real-git-unstage-success"
  :lane "W3-11")
(:id "r5:git-unstage-file:git:missing"
  :commands (:git-unstage-file)
  :rule :r5
  :entry "mx"
  :state "temporary Git repository without Git on PATH"
  :outcome "missing"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/real-git-unstage-file-missing"
  :lane "W3-11")
(:id "r5:git-unstage-file:git:nonzero"
  :commands (:git-unstage-file)
  :rule :r5
  :entry "mx"
  :state "temporary Git repository with a real Git error route"
  :outcome "nonzero"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/real-git-unstage-file-nonzero"
  :lane "W3-11")
(:id "r5:git-unstage-file:git:interrupted"
  :commands (:git-unstage-file)
  :rule :r5
  :entry "mx"
  :state "temporary Git repository with a terminating Git wrapper"
  :outcome "interrupted"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/real-git-unstage-file-interrupted"
  :lane "W3-11")
(:id "r2:git-stage-file:prompt-1:free-string:accept"
  :commands (:git-stage-file)
  :rule :r2
  :entry "mx;prompt:1:free-string"
  :state "temporary Git repository with an unstaged tracked-file change"
  :outcome "accept stages the entered tracked file"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/r2/git-stage-file/accept"
  :lane "W3-11")
(:id "r2:git-stage-file:prompt-1:free-string:cancel"
  :commands (:git-stage-file)
  :rule :r2
  :entry "mx;prompt:1:free-string"
  :state "temporary Git repository with an unstaged tracked-file change"
  :outcome "cancel leaves the Git index unchanged"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/r2/git-stage-file/cancel"
  :lane "W3-11")
(:id "r2:git-stage-file:prompt-1:free-string:empty"
  :commands (:git-stage-file)
  :rule :r2
  :entry "mx;prompt:1:free-string"
  :state "temporary Git repository with an unstaged tracked-file change"
  :outcome "empty path reports cancellation without changing the index"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/r2/git-stage-file/empty"
  :lane "W3-11")
(:id "r2:git-stage-file:prompt-1:free-string:tab"
  :commands (:git-stage-file)
  :rule :r2
  :entry "mx;prompt:1:free-string"
  :state "temporary Git repository with an unstaged tracked-file change"
  :outcome "TAB completes and stages the tracked file"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/r2/git-stage-file/tab"
  :lane "W3-11")
(:id "r2:git-stage-file:prompt-1:free-string:history"
  :commands (:git-stage-file)
  :rule :r2
  :entry "mx;prompt:1:free-string"
  :state "temporary Git repository with a modified file and a prior path prompt"
  :outcome "UP recalls and stages the prior path"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/r2/git-stage-file/history"
  :lane "W3-11")
(:id "r2:git-unstage-file:prompt-1:free-string:accept"
  :commands (:git-unstage-file)
  :rule :r2
  :entry "mx;prompt:1:free-string"
  :state "temporary Git repository with a staged tracked-file change"
  :outcome "accept removes the entered tracked file from the index"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/r2/git-unstage-file/accept"
  :lane "W3-11")
(:id "r2:git-unstage-file:prompt-1:free-string:cancel"
  :commands (:git-unstage-file)
  :rule :r2
  :entry "mx;prompt:1:free-string"
  :state "temporary Git repository with a staged tracked-file change"
  :outcome "cancel leaves the Git index unchanged"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/r2/git-unstage-file/cancel"
  :lane "W3-11")
(:id "r2:git-unstage-file:prompt-1:free-string:empty"
  :commands (:git-unstage-file)
  :rule :r2
  :entry "mx;prompt:1:free-string"
  :state "temporary Git repository with a staged tracked-file change"
  :outcome "empty path reports cancellation without changing the index"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/r2/git-unstage-file/empty"
  :lane "W3-11")
(:id "r2:git-unstage-file:prompt-1:free-string:tab"
  :commands (:git-unstage-file)
  :rule :r2
  :entry "mx;prompt:1:free-string"
  :state "temporary Git repository with a staged tracked-file change"
  :outcome "TAB completes and unstages the tracked file"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/r2/git-unstage-file/tab"
  :lane "W3-11")
(:id "r2:git-unstage-file:prompt-1:free-string:history"
  :commands (:git-unstage-file)
  :rule :r2
  :entry "mx;prompt:1:free-string"
  :state "temporary Git repository with staged tracked and untracked changes and a prior path prompt"
  :outcome "UP recalls and unstages the prior path"
  :observe (:screen_text :file_bytes :external_state)
  :scenario "git/r2/git-unstage-file/history"
  :lane "W3-11")
 (:id "r1:git-status:sections-v04" :commands (:git-status) :rule :r1 :entry "C-x g" :state "temporary Git repository with unstaged changes" :outcome "status shows staged, unstaged and untracked sections" :observe (:screen_text) :scenario "v04_p5_sections" :lane "W3-11")
 (:id "r1:git-status:keys-v04" :commands (:git-status :git-status-stage :git-status-unstage :git-status-diff :git-status-open :git-status-refresh :git-status-quit) :rule :r1 :entry "C-x g and local keys" :state "temporary Git repository with unstaged changes" :outcome "local keys operate on the selected file" :observe (:screen_text :external_state) :scenario "v04_p5_keys" :lane "W3-11")
 (:id "r1:git-status:discard-v04" :commands (:git-status :git-status-discard) :rule :r1 :entry "C-x g and k" :state "temporary Git repository with unstaged changes" :outcome "only yes discards the selected file changes" :observe (:screen_text :file_bytes) :scenario "v04_p5_discard" :lane "W3-11")
 (:id "r1:git-status-diff:key:%7B%22keymap%22%3A%22git-status-local%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22%3D%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D" :commands (:git-status-diff) :rule :r1 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"=\",\"modifiers\":[]}]}" :state "default" :outcome "command runs from its key sequence" :observe (:screen_text) :scenario "v04_p5_keys" :lane "W3-11")
 (:id "r1:git-status-discard:key:%7B%22keymap%22%3A%22git-status-local%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22k%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D" :commands (:git-status-discard) :rule :r1 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"k\",\"modifiers\":[]}]}" :state "default" :outcome "command runs from its key sequence" :observe (:screen_text) :scenario "v04_p5_discard" :lane "W3-11")
 (:id "r1:git-status-open:key:%7B%22keymap%22%3A%22git-status-local%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22enter%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D" :commands (:git-status-open) :rule :r1 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"enter\",\"modifiers\":[]}]}" :state "default" :outcome "command runs from its key sequence" :observe (:screen_text) :scenario "v04_p5_keys" :lane "W3-11")
 (:id "r1:git-status-quit:key:%7B%22keymap%22%3A%22git-status-local%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22q%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D" :commands (:git-status-quit) :rule :r1 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"q\",\"modifiers\":[]}]}" :state "default" :outcome "command runs from its key sequence" :observe (:screen_text) :scenario "v04_p5_keys" :lane "W3-11")
 (:id "r1:git-status-refresh:key:%7B%22keymap%22%3A%22git-status-local%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22g%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D" :commands (:git-status-refresh) :rule :r1 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"g\",\"modifiers\":[]}]}" :state "default" :outcome "command runs from its key sequence" :observe (:screen_text) :scenario "v04_p5_keys" :lane "W3-11")
 (:id "r1:git-status-stage:key:%7B%22keymap%22%3A%22git-status-local%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22s%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D" :commands (:git-status-stage) :rule :r1 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"s\",\"modifiers\":[]}]}" :state "default" :outcome "command runs from its key sequence" :observe (:screen_text) :scenario "v04_p5_keys" :lane "W3-11")
 (:id "r1:git-status-unstage:key:%7B%22keymap%22%3A%22git-status-local%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22u%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D" :commands (:git-status-unstage) :rule :r1 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"u\",\"modifiers\":[]}]}" :state "default" :outcome "command runs from its key sequence" :observe (:screen_text) :scenario "v04_p5_keys" :lane "W3-11")
 (:id "r2:git-status-discard:prompt-1:free-string:accept" :commands (:git-status-discard) :rule :r2 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"k\",\"modifiers\":[]}]};prompt:1:free-string" :state "prompt:free-string" :outcome "accept" :observe (:screen_text) :scenario "v04_p5_discard" :lane "W3-11")
 (:id "r2:git-status-discard:prompt-1:free-string:cancel" :commands (:git-status-discard) :rule :r2 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"k\",\"modifiers\":[]}]};prompt:1:free-string" :state "prompt:free-string" :outcome "cancel" :observe (:screen_text) :scenario "v04_p5_discard" :lane "W3-11")
 (:id "r2:git-status-discard:prompt-1:free-string:empty" :commands (:git-status-discard) :rule :r2 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"k\",\"modifiers\":[]}]};prompt:1:free-string" :state "prompt:free-string" :outcome "empty" :observe (:screen_text) :scenario "v04_p5_prompt_empty" :lane "W3-11")
 (:id "r2:git-status-discard:prompt-1:free-string:tab" :commands (:git-status-discard) :rule :r2 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"k\",\"modifiers\":[]}]};prompt:1:free-string" :state "prompt:free-string" :outcome "tab" :observe (:screen_text) :scenario "v04_p5_prompt_tab" :lane "W3-11")
 (:id "r2:git-status-discard:prompt-1:free-string:history" :commands (:git-status-discard) :rule :r2 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"k\",\"modifiers\":[]}]};prompt:1:free-string" :state "prompt:free-string" :outcome "history" :observe (:screen_text) :scenario "v04_p5_prompt_history" :lane "W3-11")
 (:id "r5:git-status-diff:git:success" :commands (:git-status-diff) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"=\",\"modifiers\":[]}]}" :state "tool:git" :outcome "success" :observe (:external_state) :scenario "v04_p5_keys" :lane "W3-11")
 (:id "r5:git-status-diff:git:missing" :commands (:git-status-diff) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"=\",\"modifiers\":[]}]}" :state "tool:git" :outcome "missing" :observe (:external_state) :scenario "v04_p5_failure_diff_missing" :lane "W3-11")
 (:id "r5:git-status-diff:git:nonzero" :commands (:git-status-diff) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"=\",\"modifiers\":[]}]}" :state "tool:git" :outcome "nonzero" :observe (:external_state) :scenario "v04_p5_failure_diff_nonzero" :lane "W3-11")
 (:id "r5:git-status-diff:git:interrupted" :commands (:git-status-diff) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"=\",\"modifiers\":[]}]}" :state "tool:git" :outcome "interrupted" :observe (:external_state) :scenario "v04_p5_failure_diff_interrupted" :lane "W3-11")
 (:id "r5:git-status-discard:git:success" :commands (:git-status-discard) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"k\",\"modifiers\":[]}]}" :state "tool:git" :outcome "success" :observe (:external_state) :scenario "v04_p5_discard" :lane "W3-11")
 (:id "r5:git-status-discard:git:missing" :commands (:git-status-discard) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"k\",\"modifiers\":[]}]}" :state "tool:git" :outcome "missing" :observe (:external_state) :scenario "v04_p5_failure_discard_missing" :lane "W3-11")
 (:id "r5:git-status-discard:git:nonzero" :commands (:git-status-discard) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"k\",\"modifiers\":[]}]}" :state "tool:git" :outcome "nonzero" :observe (:external_state) :scenario "v04_p5_failure_discard_nonzero" :lane "W3-11")
 (:id "r5:git-status-discard:git:interrupted" :commands (:git-status-discard) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"k\",\"modifiers\":[]}]}" :state "tool:git" :outcome "interrupted" :observe (:external_state) :scenario "v04_p5_failure_discard_interrupted" :lane "W3-11")
 (:id "r5:git-status-refresh:git:success" :commands (:git-status-refresh) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"g\",\"modifiers\":[]}]}" :state "tool:git" :outcome "success" :observe (:external_state) :scenario "v04_p5_keys" :lane "W3-11")
 (:id "r5:git-status-refresh:git:missing" :commands (:git-status-refresh) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"g\",\"modifiers\":[]}]}" :state "tool:git" :outcome "missing" :observe (:external_state) :scenario "v04_p5_failure_refresh_missing" :lane "W3-11")
 (:id "r5:git-status-refresh:git:nonzero" :commands (:git-status-refresh) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"g\",\"modifiers\":[]}]}" :state "tool:git" :outcome "nonzero" :observe (:external_state) :scenario "v04_p5_failure_refresh_nonzero" :lane "W3-11")
 (:id "r5:git-status-refresh:git:interrupted" :commands (:git-status-refresh) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"g\",\"modifiers\":[]}]}" :state "tool:git" :outcome "interrupted" :observe (:external_state) :scenario "v04_p5_failure_refresh_interrupted" :lane "W3-11")
 (:id "r5:git-status-stage:git:success" :commands (:git-status-stage) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"s\",\"modifiers\":[]}]}" :state "tool:git" :outcome "success" :observe (:external_state) :scenario "v04_p5_keys" :lane "W3-11")
 (:id "r5:git-status-stage:git:missing" :commands (:git-status-stage) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"s\",\"modifiers\":[]}]}" :state "tool:git" :outcome "missing" :observe (:external_state) :scenario "v04_p5_failure_stage_missing" :lane "W3-11")
 (:id "r5:git-status-stage:git:nonzero" :commands (:git-status-stage) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"s\",\"modifiers\":[]}]}" :state "tool:git" :outcome "nonzero" :observe (:external_state) :scenario "v04_p5_failure_stage_nonzero" :lane "W3-11")
 (:id "r5:git-status-stage:git:interrupted" :commands (:git-status-stage) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"s\",\"modifiers\":[]}]}" :state "tool:git" :outcome "interrupted" :observe (:external_state) :scenario "v04_p5_failure_stage_interrupted" :lane "W3-11")
 (:id "r5:git-status-unstage:git:success" :commands (:git-status-unstage) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"u\",\"modifiers\":[]}]}" :state "tool:git" :outcome "success" :observe (:external_state) :scenario "v04_p5_keys" :lane "W3-11")
 (:id "r5:git-status-unstage:git:missing" :commands (:git-status-unstage) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"u\",\"modifiers\":[]}]}" :state "tool:git" :outcome "missing" :observe (:external_state) :scenario "v04_p5_failure_unstage_missing" :lane "W3-11")
 (:id "r5:git-status-unstage:git:nonzero" :commands (:git-status-unstage) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"u\",\"modifiers\":[]}]}" :state "tool:git" :outcome "nonzero" :observe (:external_state) :scenario "v04_p5_failure_unstage_nonzero" :lane "W3-11")
 (:id "r5:git-status-unstage:git:interrupted" :commands (:git-status-unstage) :rule :r5 :entry "key:{\"keymap\":\"git-status-local\",\"sequence\":[{\"key\":\"u\",\"modifiers\":[]}]}" :state "tool:git" :outcome "interrupted" :observe (:external_state) :scenario "v04_p5_failure_unstage_interrupted" :lane "W3-11")

 (:id "r6:v05-sync:git-status" :commands (:git-status) :rule :r6 :lane "S5-SYNC" :entry "mx" :state "terminal answers DECRQM 2026" :outcome "each listed file is an OSC 8 file link and every frame is enclosed" :observe (:screen_text :external_state) :scenario "v05_sync_git_status"))
