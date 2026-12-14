"""Commands that act on the other window: show a file or buffer, scroll it."""

import os
import tempfile

from loom_e2e.registry import scenario
from loom_e2e.session import Session

from .v04_win_resize import expect_rows, prefix, split_below


def _file(directory, name, text):
    path = os.path.join(directory, name)
    with open(path, "w", encoding="utf-8") as handle:
        handle.write(text)
    return path


def expect_row_text(session, row, text):
    session.wait_until(
        lambda screen: screen.text(row).startswith(text),
        what=f"row {row} starting with {text!r}",
    )
    session.assert_external_state(
        f"row {row}", session.screen.text(row).startswith(text), True
    )


@scenario("v04_win_find_file_other_window", commands=["find-file-other-window", "other-window"])
def find_file_other_window(binary):
    with tempfile.TemporaryDirectory(prefix="loom-win-") as directory:
        first = _file(directory, "first.txt", "first-body\n")
        second = _file(directory, "second.txt", "second-body\n")
        third = _file(directory, "third.txt", "third-body\n")
        with Session(binary, [first]) as session:
            session.wait_ready()
            # A lone window is split and the file opens in the new, lower window.
            session.send(b"\x18" + b"4f")
            session.wait_for_region_text("minibuffer", "Find file in other window: ")
            session.type(second)
            session.key("RET")
            expect_rows(session, [11], "first.txt")
            expect_rows(session, [22], "second.txt")
            expect_row_text(session, 0, "first-body")
            expect_row_text(session, 12, "second-body")
            # With two windows the file goes to the window C-x o would select.
            session.send(b"\x18" + b"o")
            expect_rows(session, [11], "first.txt")
            session.send(b"\x18" + b"4f")
            session.wait_for_region_text("minibuffer", "Find file in other window: ")
            session.type(third)
            session.key("RET")
            expect_rows(session, [22], "third.txt")
            expect_row_text(session, 0, "first-body")
            expect_row_text(session, 12, "third-body")
            session.quit()


@scenario("v04_win_find_file_other_window_cancel", commands=["find-file-other-window"])
def find_file_other_window_cancel(binary):
    with tempfile.TemporaryDirectory(prefix="loom-win-") as directory:
        first = _file(directory, "first.txt", "first-body\n")
        with Session(binary, [first]) as session:
            session.wait_ready()
            session.send(b"\x18" + b"4f")
            session.wait_for_region_text("minibuffer", "Find file in other window: ")
            session.send(b"\x07")
            session.wait_for_region_text("minibuffer", "Quit")
            # The cancelled prompt left a single window.
            expect_rows(session, [22], "first.txt")
            session.quit()


@scenario(
    "v04_win_switch_to_buffer_other_window",
    commands=["find-file", "switch-to-buffer-other-window"],
)
def switch_to_buffer_other_window(binary):
    with tempfile.TemporaryDirectory(prefix="loom-win-") as directory:
        first = _file(directory, "first.txt", "first-body\n")
        second = _file(directory, "second.txt", "second-body\n")
        with Session(binary, [first]) as session:
            session.wait_ready()
            session.send(b"\x18" + b"\x06")
            session.wait_for_region_text("minibuffer", "Find file: ")
            session.type(second)
            session.key("RET")
            expect_row_text(session, 0, "second-body")
            session.send(b"\x18" + b"4b")
            session.wait_for_region_text("minibuffer", "Switch to buffer in other window: ")
            session.type("first.txt")
            session.key("RET")
            expect_rows(session, [11], "second.txt")
            expect_rows(session, [22], "first.txt")
            expect_row_text(session, 0, "second-body")
            expect_row_text(session, 12, "first-body")
            session.quit()


@scenario("v04_win_scroll_other", commands=["split-window-below", "scroll-other-window", "other-window"])
def scroll_other(binary):
    with tempfile.TemporaryDirectory(prefix="loom-win-") as directory:
        path = _file(
            directory, "long.txt", "".join(f"line{index}\n" for index in range(80))
        )
        with Session(binary, [path]) as session:
            session.wait_ready()
            split_below(session)
            expect_rows(session, [11, 22], "long.txt")
            expect_row_text(session, 12, "line0")
            # C-M-v scrolls the upper window by its body height; the lower one stays.
            session.send(b"\x1b\x16")
            expect_row_text(session, 0, "line11")
            expect_row_text(session, 12, "line0")
            session.wait_for_cursor(12, 0)
            prefix(session, "2")
            session.send(b"\x1b\x16")
            expect_row_text(session, 0, "line33")
            prefix(session, "-1")
            session.send(b"\x1b\x16")
            expect_row_text(session, 0, "line22")
            # The scrolled window's point was pushed to its last row by the scroll back;
            # the selected window's point did not move.
            session.send(b"\x18" + b"o")
            session.wait_for_cursor(10, 0)
            expect_row_text(session, 0, "line22")
            session.quit()
