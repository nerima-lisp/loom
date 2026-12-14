((:id "r1:delete-other-windows:key:%7B%22keymap%22%3A%22global%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22x%22%2C%22modifiers%22%3A%5B%22control%22%5D%7D%2C%7B%22key%22%3A%221%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D"
 :commands ("delete-other-windows")
 :rule :r1
 :lane "W3-10"
 :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"1\",\"modifiers\":[]}]}"
 :state "default"
 :outcome "command runs from its key sequence"
 :observe (:screen_text)
 :scenario "command-path/r1/delete-other-windows/key") (:id "wpt:restore" :commands ("split-window-below" "other-window" "end-of-buffer") :rule :r1 :lane "W3-10" :entry "key:other-window" :state "two windows" :outcome "point is restored" :observe (:cursor :screen_text) :scenario "v04_wpt_restore") (:id "wpt:insert" :commands ("split-window-below" "other-window" "end-of-buffer" "beginning-of-buffer") :rule :r1 :lane "W3-10" :entry "key:other-window" :state "two windows" :outcome "point follows insertion" :observe (:cursor :screen_text :file_bytes) :scenario "v04_wpt_insert")

(:id "r1:delete-other-windows:mx"
 :commands ("delete-other-windows")
 :rule :r1
 :lane "W3-10"
 :entry "mx"
 :state "default"
 :outcome "command runs from M-x"
 :observe (:screen_text)
 :scenario "command-path/r1/delete-other-windows/mx")

(:id "r1:delete-window:key:%7B%22keymap%22%3A%22global%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22x%22%2C%22modifiers%22%3A%5B%22control%22%5D%7D%2C%7B%22key%22%3A%220%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D"
 :commands ("delete-window")
 :rule :r1
 :lane "W3-10"
 :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"0\",\"modifiers\":[]}]}"
 :state "default"
 :outcome "command runs from its key sequence"
 :observe (:screen_text)
 :scenario "command-path/r1/delete-window/key")

(:id "r1:delete-window:mx"
 :commands ("delete-window")
 :rule :r1
 :lane "W3-10"
 :entry "mx"
 :state "default"
 :outcome "command runs from M-x"
 :observe (:screen_text)
 :scenario "command-path/r1/delete-window/mx")

(:id "r1:other-window:key:%7B%22keymap%22%3A%22global%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22x%22%2C%22modifiers%22%3A%5B%22control%22%5D%7D%2C%7B%22key%22%3A%22o%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D"
 :commands ("other-window")
 :rule :r1
 :lane "W3-10"
 :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"o\",\"modifiers\":[]}]}"
 :state "default"
 :outcome "command runs from its key sequence"
 :observe (:screen_text)
 :scenario "command-path/r1/other-window/key")

(:id "r1:other-window:mx"
 :commands ("other-window")
 :rule :r1
 :lane "W3-10"
 :entry "mx"
 :state "default"
 :outcome "command runs from M-x"
 :observe (:screen_text)
 :scenario "command-path/r1/other-window/mx")

(:id "r1:scroll-down-command:key:%7B%22keymap%22%3A%22global%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22v%22%2C%22modifiers%22%3A%5B%22alt%22%5D%7D%5D%7D"
 :commands ("scroll-down-command")
 :rule :r1
 :lane "W3-10"
 :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"v\",\"modifiers\":[\"alt\"]}]}"
 :state "default"
 :outcome "command runs from its key sequence"
 :observe (:screen_text)
 :scenario "command-path/r1/scroll-down-command/key")

(:id "r1:scroll-down-command:mx"
 :commands ("scroll-down-command")
 :rule :r1
 :lane "W3-10"
 :entry "mx"
 :state "default"
 :outcome "command runs from M-x"
 :observe (:screen_text)
 :scenario "command-path/r1/scroll-down-command/mx")

(:id "r1:scroll-up-command:key:%7B%22keymap%22%3A%22global%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22v%22%2C%22modifiers%22%3A%5B%22control%22%5D%7D%5D%7D"
 :commands ("scroll-up-command")
 :rule :r1
 :lane "W3-10"
 :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"v\",\"modifiers\":[\"control\"]}]}"
 :state "default"
 :outcome "command runs from its key sequence"
 :observe (:screen_text)
 :scenario "command-path/r1/scroll-up-command/key")

(:id "r1:scroll-up-command:mx"
 :commands ("scroll-up-command")
 :rule :r1
 :lane "W3-10"
 :entry "mx"
 :state "default"
 :outcome "command runs from M-x"
 :observe (:screen_text)
 :scenario "command-path/r1/scroll-up-command/mx")

(:id "r1:split-window-below:key:%7B%22keymap%22%3A%22global%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22x%22%2C%22modifiers%22%3A%5B%22control%22%5D%7D%2C%7B%22key%22%3A%222%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D"
 :commands ("split-window-below")
 :rule :r1
 :lane "W3-10"
 :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"2\",\"modifiers\":[]}]}"
 :state "default"
 :outcome "command runs from its key sequence"
 :observe (:screen_text)
 :scenario "command-path/r1/split-window-below/key")

(:id "r1:split-window-below:mx"
 :commands ("split-window-below")
 :rule :r1
 :lane "W3-10"
 :entry "mx"
 :state "default"
 :outcome "command runs from M-x"
 :observe (:screen_text)
 :scenario "command-path/r1/split-window-below/mx")

(:id "r1:split-window-right:key:%7B%22keymap%22%3A%22global%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22x%22%2C%22modifiers%22%3A%5B%22control%22%5D%7D%2C%7B%22key%22%3A%223%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D"
 :commands ("split-window-right")
 :rule :r1
 :lane "W3-10"
 :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"3\",\"modifiers\":[]}]}"
 :state "default"
 :outcome "command runs from its key sequence"
 :observe (:screen_text)
 :scenario "command-path/r1/split-window-right/key")

(:id "r1:split-window-right:mx"
 :commands ("split-window-right")
 :rule :r1
 :lane "W3-10"
 :entry "mx"
 :state "default"
 :outcome "command runs from M-x"
 :observe (:screen_text)
 :scenario "command-path/r1/split-window-right/mx")

(:id "r1:find-file-other-window:key:%7B%22keymap%22%3A%22global%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22x%22%2C%22modifiers%22%3A%5B%22control%22%5D%7D%2C%7B%22key%22%3A%224%22%2C%22modifiers%22%3A%5B%5D%7D%2C%7B%22key%22%3A%22f%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D" :commands ("find-file-other-window") :rule :r1 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"4\",\"modifiers\":[]},{\"key\":\"f\",\"modifiers\":[]}]}" :state "a file is open in one window" :outcome "the command opens its other-window prompt without changing the file bytes" :observe (:screen_text) :scenario "command-path/r1/find-file-other-window/key")

(:id "r1:find-file-other-window:mx" :commands ("execute-extended-command" "find-file-other-window") :rule :r1 :lane "W3-10" :entry "mx" :state "a file is open in one window" :outcome "the command opens its other-window prompt without changing the file bytes" :observe (:screen_text) :scenario "command-path/r1/find-file-other-window/mx")

(:id "r1:switch-to-buffer-other-window:key:%7B%22keymap%22%3A%22global%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22x%22%2C%22modifiers%22%3A%5B%22control%22%5D%7D%2C%7B%22key%22%3A%224%22%2C%22modifiers%22%3A%5B%5D%7D%2C%7B%22key%22%3A%22b%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D" :commands ("switch-to-buffer-other-window") :rule :r1 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"4\",\"modifiers\":[]},{\"key\":\"b\",\"modifiers\":[]}]}" :state "a file is open in one window" :outcome "the command opens its other-window prompt without changing the file bytes" :observe (:screen_text) :scenario "command-path/r1/switch-to-buffer-other-window/key")

(:id "r1:switch-to-buffer-other-window:mx" :commands ("execute-extended-command" "switch-to-buffer-other-window") :rule :r1 :lane "W3-10" :entry "mx" :state "a file is open in one window" :outcome "the command opens its other-window prompt without changing the file bytes" :observe (:screen_text) :scenario "command-path/r1/switch-to-buffer-other-window/mx")

(:id "r1:scroll-other-window:key:%7B%22keymap%22%3A%22global%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22v%22%2C%22modifiers%22%3A%5B%22alt%22%2C%22control%22%5D%7D%5D%7D" :commands ("scroll-other-window") :rule :r1 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"v\",\"modifiers\":[\"alt\",\"control\"]}]}" :state "two windows" :outcome "command runs from its key sequence" :observe (:screen_text) :scenario "command-path/r1/scroll-other-window/key")

(:id "r1:scroll-other-window:mx" :commands ("execute-extended-command" "scroll-other-window") :rule :r1 :lane "W3-10" :entry "mx" :state "two windows" :outcome "command runs from M-x" :observe (:screen_text) :scenario "command-path/r1/scroll-other-window/mx")

(:id "r1:enlarge-window:key:%7B%22keymap%22%3A%22global%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22x%22%2C%22modifiers%22%3A%5B%22control%22%5D%7D%2C%7B%22key%22%3A%22%5E%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D" :commands ("enlarge-window") :rule :r1 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"^\",\"modifiers\":[]}]}" :state "two windows" :outcome "command runs from its key sequence" :observe (:screen_text) :scenario "command-path/r1/enlarge-window/key")

(:id "r1:enlarge-window:mx" :commands ("execute-extended-command" "enlarge-window") :rule :r1 :lane "W3-10" :entry "mx" :state "two windows" :outcome "command runs from M-x" :observe (:screen_text) :scenario "command-path/r1/enlarge-window/mx")

(:id "r1:shrink-window-horizontally:key:%7B%22keymap%22%3A%22global%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22x%22%2C%22modifiers%22%3A%5B%22control%22%5D%7D%2C%7B%22key%22%3A%22%7B%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D" :commands ("shrink-window-horizontally") :rule :r1 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"{\",\"modifiers\":[]}]}" :state "two windows" :outcome "command runs from its key sequence" :observe (:screen_text) :scenario "command-path/r1/shrink-window-horizontally/key")

(:id "r1:shrink-window-horizontally:mx" :commands ("execute-extended-command" "shrink-window-horizontally") :rule :r1 :lane "W3-10" :entry "mx" :state "two windows" :outcome "command runs from M-x" :observe (:screen_text) :scenario "command-path/r1/shrink-window-horizontally/mx")

(:id "r1:enlarge-window-horizontally:key:%7B%22keymap%22%3A%22global%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22x%22%2C%22modifiers%22%3A%5B%22control%22%5D%7D%2C%7B%22key%22%3A%22%7D%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D" :commands ("enlarge-window-horizontally") :rule :r1 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"}\",\"modifiers\":[]}]}" :state "two windows" :outcome "command runs from its key sequence" :observe (:screen_text) :scenario "command-path/r1/enlarge-window-horizontally/key")

(:id "r1:enlarge-window-horizontally:mx" :commands ("execute-extended-command" "enlarge-window-horizontally") :rule :r1 :lane "W3-10" :entry "mx" :state "two windows" :outcome "command runs from M-x" :observe (:screen_text) :scenario "command-path/r1/enlarge-window-horizontally/mx")

(:id "r1:balance-windows:key:%7B%22keymap%22%3A%22global%22%2C%22sequence%22%3A%5B%7B%22key%22%3A%22x%22%2C%22modifiers%22%3A%5B%22control%22%5D%7D%2C%7B%22key%22%3A%22%2B%22%2C%22modifiers%22%3A%5B%5D%7D%5D%7D" :commands ("balance-windows") :rule :r1 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"+\",\"modifiers\":[]}]}" :state "two windows" :outcome "command runs from its key sequence" :observe (:screen_text) :scenario "command-path/r1/balance-windows/key")

(:id "r1:balance-windows:mx" :commands ("execute-extended-command" "balance-windows") :rule :r1 :lane "W3-10" :entry "mx" :state "two windows" :outcome "command runs from M-x" :observe (:screen_text) :scenario "command-path/r1/balance-windows/mx")

(:id "r2:switch-to-buffer-other-window:prompt-1:completion:accept" :commands ("switch-to-buffer-other-window") :rule :r2 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"4\",\"modifiers\":[]},{\"key\":\"b\",\"modifiers\":[]}]};prompt:1:completion" :state "prompt:completion" :outcome "accept" :observe (:screen_text) :scenario "command-path/r2/switch-to-buffer-other-window/prompt-1/accept")

(:id "r2:switch-to-buffer-other-window:prompt-1:completion:cancel" :commands ("switch-to-buffer-other-window") :rule :r2 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"4\",\"modifiers\":[]},{\"key\":\"b\",\"modifiers\":[]}]};prompt:1:completion" :state "prompt:completion" :outcome "cancel" :observe (:screen_text) :scenario "command-path/r2/switch-to-buffer-other-window/prompt-1/cancel")

(:id "r2:switch-to-buffer-other-window:prompt-1:completion:empty" :commands ("switch-to-buffer-other-window") :rule :r2 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"4\",\"modifiers\":[]},{\"key\":\"b\",\"modifiers\":[]}]};prompt:1:completion" :state "prompt:completion" :outcome "empty" :observe (:screen_text) :scenario "command-path/r2/switch-to-buffer-other-window/prompt-1/empty")

(:id "r2:switch-to-buffer-other-window:prompt-1:completion:tab" :commands ("switch-to-buffer-other-window") :rule :r2 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"4\",\"modifiers\":[]},{\"key\":\"b\",\"modifiers\":[]}]};prompt:1:completion" :state "prompt:completion" :outcome "tab" :observe (:screen_text) :scenario "command-path/r2/switch-to-buffer-other-window/prompt-1/tab")

(:id "r2:switch-to-buffer-other-window:prompt-1:completion:history" :commands ("switch-to-buffer-other-window") :rule :r2 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"4\",\"modifiers\":[]},{\"key\":\"b\",\"modifiers\":[]}]};prompt:1:completion" :state "prompt:completion" :outcome "history" :observe (:screen_text) :scenario "command-path/r2/switch-to-buffer-other-window/prompt-1/history")

(:id "r2:switch-to-buffer-other-window:prompt-1:completion:invalid" :commands ("switch-to-buffer-other-window") :rule :r2 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"4\",\"modifiers\":[]},{\"key\":\"b\",\"modifiers\":[]}]};prompt:1:completion" :state "prompt:completion" :outcome "invalid" :observe (:screen_text) :scenario "command-path/r2/switch-to-buffer-other-window/prompt-1/invalid")

(:id "r2:find-file-other-window:prompt-1:free-string:accept" :commands ("find-file-other-window") :rule :r2 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"4\",\"modifiers\":[]},{\"key\":\"f\",\"modifiers\":[]}]};prompt:1:free-string" :state "prompt:free-string" :outcome "accept" :observe (:screen_text) :scenario "command-path/r2/find-file-other-window/prompt-1/accept")

(:id "r2:find-file-other-window:prompt-1:free-string:cancel" :commands ("find-file-other-window") :rule :r2 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"4\",\"modifiers\":[]},{\"key\":\"f\",\"modifiers\":[]}]};prompt:1:free-string" :state "prompt:free-string" :outcome "cancel" :observe (:screen_text) :scenario "command-path/r2/find-file-other-window/prompt-1/cancel")

(:id "r2:find-file-other-window:prompt-1:free-string:empty" :commands ("find-file-other-window") :rule :r2 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"4\",\"modifiers\":[]},{\"key\":\"f\",\"modifiers\":[]}]};prompt:1:free-string" :state "prompt:free-string" :outcome "empty" :observe (:screen_text) :scenario "command-path/r2/find-file-other-window/prompt-1/empty")

(:id "r2:find-file-other-window:prompt-1:free-string:tab" :commands ("find-file-other-window") :rule :r2 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"4\",\"modifiers\":[]},{\"key\":\"f\",\"modifiers\":[]}]};prompt:1:free-string" :state "prompt:free-string" :outcome "tab" :observe (:screen_text) :scenario "command-path/r2/find-file-other-window/prompt-1/tab")

(:id "r2:find-file-other-window:prompt-1:free-string:history" :commands ("find-file-other-window") :rule :r2 :lane "W3-10" :entry "key:{\"keymap\":\"global\",\"sequence\":[{\"key\":\"x\",\"modifiers\":[\"control\"]},{\"key\":\"4\",\"modifiers\":[]},{\"key\":\"f\",\"modifiers\":[]}]};prompt:1:free-string" :state "prompt:free-string" :outcome "history" :observe (:screen_text) :scenario "command-path/r2/find-file-other-window/prompt-1/history"))
