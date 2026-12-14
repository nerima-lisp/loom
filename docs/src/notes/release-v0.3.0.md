# loom v0.3.0

This release adds consistent colors and visible control characters, key hints,
completion annotations, prioritized mode-line segments, inline language-server
diagnostics, automatic session recovery, and a startup screen.

## Features

### Colors and visible control characters

loom selects a Dracula or Alucard color palette based on the terminal background
and uses terminal color support to choose RGB, 256-color, or 16-color output.
The palette applies to decorations such as syntax highlighting, selections,
popups, and diagnostics.

Control characters in the buffer are shown as visible caret notation. C1
characters (U+0080–U+009F) use an escaped representation. Cursor movement and
horizontal scrolling account for their displayed width, while saving preserves
the original bytes.

### Key hints and completion

After a prefix key such as `C-x`, loom shows available continuations and command
names if no next key is pressed for 600 ms. The hint disappears when you press
a key or `C-g`.

Minibuffer completion displays a selectable list with candidate annotations.
Use the arrow keys to move through candidates, `RET` to accept the selected
candidate, and `M-RET` to accept the text as entered.

### Mode line and language-server feedback

The mode line displays prioritized segments and drops lower-priority details
when the window is narrow. It includes a Git branch for file-backed buffers
when available.

Language-server diagnostics appear in the buffer gutter and at the end of the
affected line. Hover details are shown in a framed popup.

### Confirmation prompts

Confirmation prompts use a consistent two-step format. The prompt first shows
the available choices; pressing `RET` displays the second step, where the
choice keys complete or cancel the action.

### Session recovery and startup screen

loom automatically saves and restores file-backed session state across runs.
When started without file arguments, it restores the previous session when one
is available. Otherwise it opens a startup screen with recent files and
shortcuts to open a file or directory.

The startup screen also appears when automatic restoration cannot begin. Files
that cannot be restored are skipped, and a failed session read is recorded in
`*Messages*`.
