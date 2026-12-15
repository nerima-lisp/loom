"""FR-L2 icons and Powerline acceptance."""
import json
import os
import tempfile
from pathlib import Path

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session
from loom_e2e.terminal_replies import TerminalReplies


def icons(binary):
    with tempfile.TemporaryDirectory(prefix="loom-l2-") as directory:
        with open(os.path.join(directory, "sample.lisp"), "w", encoding="utf-8") as stream:
            stream.write("(print 1)\n")
        with Session(binary, [directory], auto_probe=False, terminal=TerminalReplies()) as session:
            session.wait_ready()
            session.send(keys.ctrl("x") + keys.text("d"))
            session.wait_for_text("sample.lisp")
            session.assert_screen_text("\ue6b0 sample.lisp", match="starts_with", row=0)
            session.assert_external_state("Powerline ends", any("\ue0b6" in line and "\ue0b4" in line for line in session.screen.lines()), True)
            _output, code = session.quit()
            session.observe_exit_code(code, expected=0)
        with Session(binary, [os.path.join(directory, "sample.lisp")], auto_probe=False, terminal=TerminalReplies()) as session:
            session.wait_ready()
            session.wait_for_region_text("mode-line", " Common Lisp")
            session.assert_screen_text(" Common Lisp", match="contains", region="mode-line")
            session.extended_command("list-buffers")
            session.wait_for_text("*Buffer List*")
            session.assert_external_state("Lisp buffer icon", any(line.startswith(" ") and "sample.lisp" in line for line in session.screen.lines()), True)
            _output, code = session.quit()
            session.observe_exit_code(code, expected=0)


_CASES = json.loads(Path(__file__).with_name("command-paths.json").read_text(encoding="utf-8"))
for case in _CASES["scenarios"]:
    scenario(case["name"], commands=case["commands"])(icons)
