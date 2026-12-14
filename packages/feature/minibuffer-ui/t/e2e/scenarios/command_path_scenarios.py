"""M-x availability annotation acceptance scenarios."""

import json
import os
import tempfile
from pathlib import Path

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session

_WAIT = 3.0


def _rows(session, name):
    return [line for line in session.screen.lines() if name in line]


def _open_palette(session, name):
    session.send(keys.meta("x"))
    session.type(name)
    session.wait_until(
        lambda _screen: len(_rows(session, name)) >= 2,
        timeout=_WAIT,
        what=f"palette row for {name}",
    )


def _annotated(session, name, label):
    return any(label in line for line in _rows(session, name))


def _expect_annotation(session, name, label, present):
    if present:
        session.wait_until(
            lambda _screen: _annotated(session, name, label),
            timeout=_WAIT,
            what=f"{label} on the {name} row",
        )
    session.assert_external_state(
        f"{label} on the {name} row", _annotated(session, name, label), present
    )


def _close_palette(session):
    session.send(keys.ctrl("g"))
    session.wait_for_text_absent("M-x ", timeout=_WAIT)


def read_only(binary):
    with tempfile.TemporaryDirectory(prefix="loom-pl4-") as directory:
        path = os.path.join(directory, "buffer.txt")
        with open(path, "w", encoding="utf-8") as source:
            source.write("alpha\nbeta\n")
        with Session(binary, [path]) as session:
            session.wait_ready()
            _open_palette(session, "kill-line")
            _expect_annotation(session, "kill-line", "read-only", False)
            _close_palette(session)
            session.send(keys.ctrl("x") + keys.ctrl("q"))
            session.wait_for_region_text("minibuffer", "read-only", timeout=_WAIT)
            _open_palette(session, "kill-line")
            _expect_annotation(session, "kill-line", "read-only", True)
            _close_palette(session)
            _open_palette(session, "forward-char")
            _expect_annotation(session, "forward-char", "read-only", False)
            _close_palette(session)
            session.quit()


def no_region(binary):
    with tempfile.TemporaryDirectory(prefix="loom-pl4-") as directory:
        path = os.path.join(directory, "buffer.txt")
        with open(path, "w", encoding="utf-8") as source:
            source.write("alpha\nbeta\n")
        with Session(binary, [path]) as session:
            session.wait_ready()
            _open_palette(session, "narrow-to-region")
            _expect_annotation(session, "narrow-to-region", "no region", True)
            _close_palette(session)
            session.extended_command("set-mark-command")
            session.send(keys.ctrl("f") * 3)
            _open_palette(session, "narrow-to-region")
            _expect_annotation(session, "narrow-to-region", "no region", False)
            _close_palette(session)
            session.quit()


def wrong_mode(binary):
    with Session(binary, []) as session:
        session.wait_ready()
        _open_palette(session, "buffer-menu-next-line")
        _expect_annotation(session, "buffer-menu-next-line", "wrong mode", True)
        _close_palette(session)
        session.send(keys.ctrl("x") + keys.ctrl("b"))
        session.wait_for_text("Buffer", timeout=_WAIT)
        session.send(keys.ctrl("x") + keys.text("o"))
        _open_palette(session, "buffer-menu-next-line")
        _expect_annotation(session, "buffer-menu-next-line", "wrong mode", False)
        _close_palette(session)
        session.send(keys.ctrl("x") + keys.ctrl("c"))
        session.process.wait(timeout=_WAIT)


_CASES = json.loads(
    Path(__file__).with_name("command-paths.json").read_text(encoding="utf-8")
)
_RUNNERS = {
    "v04_pl4_read_only": read_only,
    "v04_pl4_no_region": no_region,
    "v04_pl4_wrong_mode": wrong_mode,
}
for case in _CASES["scenarios"]:
    scenario(case["name"], commands=case["commands"])(_RUNNERS[case["name"]])
