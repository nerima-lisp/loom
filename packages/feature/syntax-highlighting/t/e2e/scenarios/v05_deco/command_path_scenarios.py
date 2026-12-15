"""FR-DECO terminal acceptance."""
import json
import os
import tempfile
from pathlib import Path
from unittest.mock import patch

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session


def run_case(binary, content, check, *, rows=24, name="sample.lisp"):
    with tempfile.TemporaryDirectory(prefix="loom-deco-") as directory:
        path = os.path.join(directory, name)
        with open(path, "w", encoding="utf-8") as stream:
            stream.write(content)
        with patch.dict(os.environ, {"COLORTERM": "truecolor"}), Session(binary, [path], rows=rows) as session:
            session.wait_ready()
            check(session)


def rainbow(binary):
    def check(session):
        session.wait_for_text("((((((x))))))")
        session.send(keys.ctrl("f") * 6)
        session.wait_for_region_cursor("body", 6)
        position = session.screen.find("((((((x))))))")
        row, column = position
        colors = [session.screen.cell_attrs(row, column + i)["fg"] for i in range(6)]
        expected = ["ff5555", "ffb86c", "f1fa8c", "50fa7b", "8be9fd", "bd93f9"]
        if colors != expected:
            raise AssertionError(f"nesting colors {colors!r}, expected {expected!r}")
        closing = [session.screen.cell_attrs(row, column + 7 + i)["fg"] for i in range(6)]
        if closing != colors[::-1]:
            raise AssertionError(f"closing colors {closing!r} differ from {colors[::-1]!r}")
    run_case(binary, "((((((x))))))\n", check)


def sticky(binary):
    content = "(defun sample ()\n" + "".join(f"  (print line{i})\n" for i in range(40)) + ")\n"

    def check(session):
        session.send(keys.ctrl("n") * 30)
        session.wait_for_text("line29")
        session.assert_screen_text("(defun sample ()", match="contains", row=0)
        session.send(keys.ctrl("p") * 25)
        session.wait_for_region_text("mode-line", "Ln 6,")
        session.assert_screen_text("(print line4)", match="contains", row=0)

    def small(session):
        session.send(keys.ctrl("n") * 10)
        session.wait_for_text("line9")
        session.assert_screen_text("(print line9)", match="contains", row=0)

    def other_mode(session):
        session.send(keys.ctrl("n") * 25)
        session.wait_for_text("line24")
        session.assert_screen_text("(defun sample ()", match="not_contains", row=0)

    run_case(binary, content, check)
    run_case(binary, content, small, rows=3)
    run_case(binary, content, other_mode, name="sample.txt")


def narrow(binary):
    content = "(defun sample ()\n" + "".join(f"  (print line{i})\n" for i in range(40)) + ")\n"

    def check(session):
        session.send(keys.ctrl("n") * 5)
        session.extended_command("set-mark-command")
        session.send(keys.ctrl("n") * 30)
        session.extended_command("narrow-to-region")
        session.wait_for_region_text("minibuffer", "Narrowed to the active region")
        session.wait_for_text("line33")
        session.assert_screen_text("(defun sample ()", match="not_contains", region="screen")
        session.assert_screen_text("defun sample", match="not_contains", region="mode-line")

    run_case(binary, content, check)


def breadcrumb(binary):
    def check(session):
        session.send(keys.ctrl("n") * 2)
        session.wait_for_region_text("mode-line", "defun sample > let")
        session.assert_screen_text("defun sample > let", match="contains", region="mode-line")
    run_case(binary, "(defun sample ()\n  (let ((x 1))\n    (print x)))\n", check)


_cases = json.loads(Path(__file__).with_name("command-paths.json").read_text(encoding="utf-8"))
for case in _cases["scenarios"]:
    scenario(case["name"], commands=case["commands"])(globals()[case["name"].removeprefix("v05_deco_")])
