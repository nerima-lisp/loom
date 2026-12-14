"""Synchronized output and OSC 8 file links in the *Buffer List* (FR-SYNC)."""

import os
import tempfile

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session
from loom_e2e.terminal_output import SYNC_BEGIN, SYNC_END, links, settle, sync_markers
from loom_e2e.terminal_replies import TerminalReplies

COLUMNS = 160


def _assert_frames_enclosed(session, data):
    markers = sync_markers(data)
    session.assert_external_state("output holds at least one frame", len(markers) >= 2, True)
    session.assert_external_state(
        "begin and end alternate, one pair per frame",
        markers == [SYNC_BEGIN, SYNC_END] * (len(markers) // 2),
        True,
    )
    session.assert_external_state("output starts with DEC 2026 begin", data.startswith(SYNC_BEGIN), True)
    session.assert_external_state("output ends with DEC 2026 end", data.endswith(SYNC_END), True)


def _assert_unwrapped(session, data):
    session.assert_external_state("no DEC 2026 sequence", sync_markers(data), [])
    session.assert_external_state("no OSC 8 sequence", b"\x1b]8;" in data, False)


def _quit(session):
    output, code = session.quit()
    session.observe_exit_code(code, expected=0)
    if code != 0:
        raise AssertionError(f"loom exited with {code}: {output!r}")


def _run_list_buffers(binary, terminal, check):
    with tempfile.TemporaryDirectory(prefix="loom-sync-") as directory:
        path = os.path.join(os.path.realpath(directory), "a b.txt")
        with open(path, "wb") as handle:
            handle.write(b"alpha\n")
        with Session(binary, [path], auto_probe=False, terminal=terminal, columns=COLUMNS) as session:
            session.wait_ready()
            settle(session)
            offset = len(session.output_bytes)
            session.extended_command("list-buffers")
            session.wait_for_text("*Buffer List*")
            session.wait_for_text("a b.txt")
            settle(session)
            check(session, path, session.output_bytes[offset:])
            _quit(session)


@scenario("v05_sync_frames", commands=[])
def frames(binary):
    with Session(
        binary, [], auto_probe=False, terminal=TerminalReplies.full(), columns=COLUMNS
    ) as session:
        session.wait_ready()
        session.switch_to_scratch()
        settle(session)
        offset = len(session.output_bytes)
        session.type("sync-marker")
        session.wait_for_text("sync-marker")
        settle(session)
        _assert_frames_enclosed(session, session.output_bytes[offset:])
        session.send(keys.ctrl("x") + keys.ctrl("c"))
        session.wait_for_region_text("minibuffer", "Discard changes to *scratch*? [d]iscard [c]ancel ")
        session.type("d")
        _output, code = session.process.wait()
        session.observe_exit_code(code, expected=0)
        if code != 0:
            raise AssertionError(f"loom exited with {code}")


def _check_links(session, path, data):
    _assert_frames_enclosed(session, data)
    found = links(data)
    session.assert_external_state(
        "the listed path is a link to itself", (path, path) in [(t, x) for t, x, _ in found], True
    )
    session.assert_external_state(
        "the target has no host and encodes the space",
        any(uri == "file://" + path.replace(" ", "%20") for _t, _x, uri in found),
        True,
    )


@scenario("v05_sync_buffer_list", commands=["list-buffers"])
def buffer_list(binary):
    _run_list_buffers(binary, TerminalReplies.full(), _check_links)


@scenario("v05_sync_no_response", commands=["list-buffers"])
def no_response(binary):
    _run_list_buffers(binary, TerminalReplies(), lambda session, _path, data: _assert_unwrapped(session, data))


@scenario("v05_sync_refused", commands=["list-buffers"])
def refused(binary):
    _run_list_buffers(
        binary,
        TerminalReplies.full(mode_2026=0),
        lambda session, _path, data: _assert_unwrapped(session, data),
    )


@scenario("v05_sync_wrapped_path", commands=["list-buffers"])
def wrapped_path(binary):
    with tempfile.TemporaryDirectory(prefix="loom-sync-") as directory:
        deep = os.path.join(os.path.realpath(directory), "d" * 70, "e" * 70, "f" * 70)
        os.makedirs(deep)
        path = os.path.join(deep, "wrapped.txt")
        with open(path, "wb") as handle:
            handle.write(b"alpha\n")
        with Session(
            binary, [path], auto_probe=False, terminal=TerminalReplies.full(), columns=40, rows=12
        ) as session:
            session.wait_ready()
            settle(session)
            offset = len(session.output_bytes)
            session.extended_command("list-buffers")
            session.wait_for_text("*Buffer List*")
            session.key(keys.ctrl("x") + keys.text("o"))
            session.extended_command("toggle-truncate-lines")
            settle(session)
            found = links(session.output_bytes[offset:])
            session.assert_external_state("the wrapped path is linked", bool(found), True)
            session.assert_external_state(
                "every link covers only characters of the path",
                all(text in path for _target, text, _uri in found),
                True,
            )
            _quit(session)
