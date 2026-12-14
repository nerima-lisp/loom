"""Terminal color and startup probe acceptance scenarios."""

import os
import re
import tempfile
import time
from unittest.mock import patch

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session


def _discard_and_quit(session):
    session.send(keys.ctrl("x") + keys.ctrl("c"))
    session.wait_for_region_text("minibuffer", "Discard changes to *scratch*? [d]iscard [c]ancel ")
    session.type("d")
    _output, code = session.process.wait()
    session.observe_exit_code(code, expected=0)
    if code != 0:
        raise AssertionError(f"loom exited with {code}")


def _palette_scenario(binary, term, colorterm, background, expected):
    with tempfile.TemporaryDirectory(prefix="loom-color-") as directory:
        path = os.path.join(directory, "color.lisp")
        with open(path, "w", encoding="utf-8") as source:
            source.write("; palette-comment\n")
        environment = {"COLORTERM": colorterm} if colorterm else {}
        with patch.dict(os.environ, environment, clear=False):
            if not colorterm:
                os.environ.pop("COLORTERM", None)
            with Session(binary, [path], profile=term, auto_probe=False) as session:
                deadline = time.monotonic() + 0.5
                while b"\x1b[c" not in session.output_bytes and time.monotonic() < deadline:
                    session.pump(0.01)
                session.assert_pty_output(session.output_bytes, b"\x1b]11;?")
                session.assert_pty_output(session.output_bytes, b"\x1b[c")
                session.send(b"\x1b]11;rgb:" + background + b"\x1b\\\x1b[?1;2c")
                session.wait_ready()
                session.wait_for_text("palette-comment")
                session.assert_external_state("comment SGR", bool(re.search(expected, session.output_bytes)), True)
                session.quit()


@scenario("v03_u2_truecolor_dark")
def truecolor_dark(binary):
    _palette_scenario(binary, "xterm-256color", "truecolor", b"0000/0000/0000", rb"38;2;98;114;164")


@scenario("v03_u2_truecolor_light")
def truecolor_light(binary):
    _palette_scenario(binary, "xterm-256color", "24bit", b"ffff/ffff/ffff", rb"38;2;108;102;75")


@scenario("v03_u2_256color")
def color_256(binary):
    _palette_scenario(binary, "xterm-256color", "", b"0000/0000/0000", rb"38;5;(?:1[6-9]|[2-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])(?:[;m])")


@scenario("v03_u2_ansi16")
def color_16(binary):
    _palette_scenario(binary, "xterm", "", b"0000/0000/0000", rb"38;5;(?:[0-9]|1[0-5])(?:[;m])")


@scenario("v03_u2_syntax_color")
def syntax_color(binary):
    with tempfile.TemporaryDirectory(prefix="loom-color-") as directory:
        path = os.path.join(directory, "color.lisp")
        with open(path, "w", encoding="utf-8") as source:
            source.write('; comment\n"string"\n')
        with Session(binary, [path]) as session:
            session.wait_ready()
            session.assert_pty_output(session.output_bytes, b"\x1b]11;?\x1b\\")
            session.assert_pty_output(session.output_bytes, b"\x1b[c")
            color_mode = b"38;2;" if os.environ.get("COLORTERM", "").lower() in ("truecolor", "24bit") else b"38;5;"
            session.assert_pty_output(session.output_bytes, color_mode)
            session.quit()


@scenario("v03_probe_no_response")
def probe_no_response(binary):
    with Session(binary, [], auto_probe=False) as session:
        session.wait_ready()
        session.assert_pty_output(session.output_bytes, b"\x1b]11;?")
        session.assert_external_state(
            "initial frame within 300ms", session.first_screen_at - session.started_at < 0.3, True
        )
        session.switch_to_scratch()
        session.type("probe-marker")
        session.wait_for_text("probe-marker")
        session.assert_screen_text("probe-marker", region="body", index=0, strip_right=True)
        _discard_and_quit(session)


@scenario("v03_probe_da1_only")
def probe_da1_only(binary):
    with Session(binary, [], auto_probe=False) as session:
        deadline = time.monotonic() + 0.5
        while b"\x1b[c" not in session.output_bytes and time.monotonic() < deadline:
            session.pump(0.01)
        session.assert_pty_output(session.output_bytes, b"\x1b[c")
        session.send(b"\x1b[?1;2c")
        session.wait_ready()
        session.switch_to_scratch()
        session.type("probe-marker")
        session.wait_for_text("probe-marker")
        session.assert_screen_text("probe-marker", region="body", index=0, strip_right=True)
        _discard_and_quit(session)


@scenario("v03_probe_startup_keys")
def probe_startup_keys(binary):
    with Session(binary, [], auto_probe=False) as session:
        session.wait_ready()
        session.quit()
        session.restart()
        deadline = time.monotonic() + 0.5
        while b"\x1b[c" not in session.output_bytes and time.monotonic() < deadline:
            session.pump(0.01)
        session.assert_pty_output(session.output_bytes, b"\x1b[c")
        session.send(b"early-key\x1b]11;rgb:0000/0000/0000\x1b\\\x1b[?1;2c")
        session.wait_ready()
        session.wait_for_text("early-key")
        session.assert_screen_text("early-key", region="body", index=0, strip_right=True)
        _discard_and_quit(session)


@scenario("v03_probe_during_evaluation")
def probe_during_evaluation(binary):
    with Session(binary, []) as session:
        session.wait_ready()
        session.send(keys.meta(":"))
        session.wait_for_region_text("minibuffer", "Eval: ")
        session.type("(progn (sleep 0.5) 42)")
        session.key("RET")
        time.sleep(0.15)
        session.send(b"\x1b]11;rgb:ffff/ffff/ffff\x07")
        session.wait_for_region_exact_text("minibuffer", "42", timeout=2.0, strip_right=True)
        session.assert_screen_text("42", match="contains", region="minibuffer")
        session.quit()


@scenario("v03_probe_late_split")
def late_split(binary):
    with Session(binary, [], auto_probe=False) as session:
        session.wait_ready()
        time.sleep(0.15)
        session.send(b"\x1b]11;rgb:ffff/")
        session.pump(0.05)
        session.send(b"ffff/ffff\x1b\\")
        session.switch_to_scratch()
        session.type("probe-marker")
        session.wait_for_text("probe-marker")
        session.assert_screen_text("probe-marker", region="body", index=0, strip_right=True)
        _discard_and_quit(session)
