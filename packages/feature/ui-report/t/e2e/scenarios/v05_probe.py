"""Terminal capability probe acceptance scenarios (FR-PROBE)."""

import time

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session
from loom_e2e.terminal_replies import TerminalReplies

COLUMNS = 120


def _discard_and_quit(session):
    session.send(keys.ctrl("x") + keys.ctrl("c"))
    session.wait_for_region_text("minibuffer", "Discard changes to *scratch*? [d]iscard [c]ancel ")
    session.type("d")
    _output, code = session.process.wait()
    session.observe_exit_code(code, expected=0)
    if code != 0:
        raise AssertionError(f"loom exited with {code}")


def _assert_first_screen_within_budget(session):
    session.assert_external_state(
        "initial frame within 300ms", session.first_screen_at - session.started_at < 0.3, True
    )


def _assert_buffer_unchanged(session):
    session.switch_to_scratch()
    session.type("probe-marker")
    session.wait_for_text("probe-marker")
    session.assert_screen_text("probe-marker", region="body", index=0, strip_right=True)


def _assert_report(session, *lines):
    session.extended_command("loom-ui-report")
    session.wait_for_text("Loom UI report")
    session.wait_for_text("*Loom-UI-Report*")
    session.assert_screen_text("*Loom-UI-Report*", match="contains", region="screen")
    for line in lines:
        session.wait_for_text(line)
        session.assert_screen_text(line, match="contains", region="body", index=None)


def _run(binary, terminal, reports, *, late=0.0):
    with Session(binary, [], auto_probe=False, terminal=terminal, columns=COLUMNS) as session:
        session.wait_ready()
        _assert_first_screen_within_budget(session)
        if late:
            deadline = time.monotonic() + late
            while time.monotonic() < deadline:
                session.pump(0.01)
        _assert_buffer_unchanged(session)
        _assert_report(session, *reports)
        _discard_and_quit(session)


@scenario("v05_probe_no_response", commands=["loom-ui-report"])
def no_response(binary):
    _run(
        binary,
        TerminalReplies(),
        [
            "L0 ASCII: enabled (always available)",
            "L1 Unicode lines: disabled (no cursor position report within 100ms)",
            "L3 Images: disabled (kitty: no reply; sixel: no DA1 reply)",
            "Synchronized output: unsupported (no DECRQM 2026 reply within 100ms)",
            "Background: dark (no OSC 11 reply within 100ms; default)",
            "DA1: no reply within 100ms",
        ],
    )


@scenario("v05_probe_delayed_150ms", commands=["loom-ui-report"])
def delayed_150ms(binary):
    _run(
        binary,
        TerminalReplies.full(delay=0.15),
        [
            "L1 Unicode lines: disabled (no cursor position report within 100ms)",
            "L3 Images: disabled (kitty: no reply; sixel: no DA1 reply)",
            "Synchronized output: unsupported (no DECRQM 2026 reply within 100ms)",
            "Background: dark (no OSC 11 reply within 100ms; default)",
            "DA1: no reply within 100ms",
        ],
        late=0.3,
    )


@scenario("v05_probe_da1_only", commands=["loom-ui-report"])
def da1_only(binary):
    _run(
        binary,
        TerminalReplies(da1=b"62;4"),
        [
            "L1 Unicode lines: disabled (no cursor position report within 100ms)",
            "L3 Images: enabled (kitty: no reply; sixel: DA1 parameter 4 present)",
            "Synchronized output: unsupported (no DECRQM 2026 reply within 100ms)",
            "DA1: replied (parameters 62;4)",
        ],
    )


@scenario("v05_probe_split_reads", commands=["loom-ui-report"])
def split_reads(binary):
    _run(
        binary,
        TerminalReplies.full(split=True),
        [
            "L1 Unicode lines: enabled (ambiguous-width character measured 1 column; CPR column 2)",
            "L3 Images: enabled (kitty: replied OK, id ",
            "Synchronized output: supported (DECRQM 2026 replied reset)",
            "Background: dark (OSC 11 replied rgb 0,0,0)",
            "DA1: replied (parameters 62;4)",
        ],
    )


@scenario("v05_probe_full_support", commands=["loom-ui-report"])
def full_support(binary):
    _run(
        binary,
        TerminalReplies.full(background=b"ffff/ffff/ffff"),
        [
            "L1 Unicode lines: enabled (ambiguous-width character measured 1 column; CPR column 2)",
            "L2 Icons and Powerline: enabled (always on; not detected)",
            "L3 Images: enabled (kitty: replied OK, id ",
            "sixel: DA1 parameter 4 present)",
            "Synchronized output: supported (DECRQM 2026 replied reset)",
            "Background: light (OSC 11 replied rgb 255,255,255)",
        ],
    )


@scenario("v05_probe_ambiguous_wide", commands=["loom-ui-report"])
def ambiguous_wide(binary):
    _run(
        binary,
        TerminalReplies.full(cursor_width=2, kitty="error", mode_2026=0, da1=b"1;2"),
        [
            "L1 Unicode lines: disabled (ambiguous-width character measured 2 columns; CPR column 3)",
            "L3 Images: disabled (kitty: replied error ENOTSUPPORTED:no graphics; sixel: DA1 parameters lack 4)",
            "Synchronized output: unsupported (DECRQM 2026 replied not recognized)",
        ],
    )
