"""Window size commands: each scenario checks window geometry on the screen."""

import os
import tempfile

from loom_e2e.registry import scenario
from loom_e2e.session import Session

NAME = "win.txt"


def _write(directory, name=NAME, lines=60):
    path = os.path.join(directory, name)
    with open(path, "w", encoding="utf-8") as handle:
        handle.write("".join(f"line{index}\n" for index in range(lines)))
    return path


def mode_rows(screen, name=NAME):
    """Rows of the window area that carry a mode line for NAME."""
    return [row for row in range(screen.rows - 1) if name in screen.text(row)]


def separator_column(screen, row=0):
    return screen.text(row).find("│")


def expect_rows(session, expected, name=NAME):
    session.wait_until(
        lambda screen: mode_rows(screen, name) == expected,
        what=f"mode lines on rows {expected}",
    )
    session.assert_external_state("mode line rows", mode_rows(session.screen, name), expected)


def expect_separator(session, expected, row=0):
    session.wait_until(
        lambda screen: separator_column(screen, row) == expected,
        what=f"window separator at column {expected}",
    )
    session.assert_external_state(
        "separator column", separator_column(session.screen, row), expected
    )


def split_below(session):
    session.send(b"\x18" + b"2")


def split_right(session):
    session.send(b"\x18" + b"3")


def prefix(session, digits):
    """Send C-u followed by DIGITS, e.g. '3' or '-2'."""
    session.send(b"\x15" + digits.encode("ascii"))


@scenario("v04_win_enlarge", commands=["split-window-below", "enlarge-window", "balance-windows"])
def enlarge(binary):
    with tempfile.TemporaryDirectory(prefix="loom-win-") as directory:
        with Session(binary, [_write(directory)]) as session:
            session.wait_ready()
            split_below(session)
            expect_rows(session, [11, 22])
            # The selected (lower) window grows by one row, then by the prefix.
            session.send(b"\x18" + b"^")
            expect_rows(session, [10, 22])
            prefix(session, "3")
            session.send(b"\x18" + b"^")
            expect_rows(session, [7, 22])
            # A negative prefix shrinks it, and a bare C-u means four rows.
            prefix(session, "-2")
            session.send(b"\x18" + b"^")
            expect_rows(session, [9, 22])
            session.send(b"\x15" + b"\x18" + b"^")
            expect_rows(session, [5, 22])
            session.quit()


@scenario("v04_win_enlarge_min", commands=["split-window-below", "enlarge-window"])
def enlarge_min(binary):
    with tempfile.TemporaryDirectory(prefix="loom-win-") as directory:
        with Session(binary, [_write(directory)]) as session:
            session.wait_ready()
            split_below(session)
            expect_rows(session, [11, 22])
            # The upper window keeps one body row above its mode line.
            prefix(session, "50")
            session.send(b"\x18" + b"^")
            expect_rows(session, [1, 22])
            session.send(b"\x18" + b"^")
            session.wait_for_region_text("minibuffer", "Cannot resize window")
            expect_rows(session, [1, 22])
            # Shrinking past the other side leaves the lower window one body row.
            prefix(session, "-50")
            session.send(b"\x18" + b"^")
            expect_rows(session, [20, 22])
            session.quit()


@scenario(
    "v04_win_horizontal",
    commands=["split-window-right", "enlarge-window-horizontally", "shrink-window-horizontally"],
)
def horizontal(binary):
    with tempfile.TemporaryDirectory(prefix="loom-win-") as directory:
        with Session(binary, [_write(directory)]) as session:
            session.wait_ready()
            split_right(session)
            expect_separator(session, 39)
            # The selected window is the right one: widening it moves the separator left.
            session.send(b"\x18" + b"}")
            expect_separator(session, 38)
            prefix(session, "9")
            session.send(b"\x18" + b"{")
            expect_separator(session, 47)
            prefix(session, "5")
            session.send(b"\x18" + b"}")
            expect_separator(session, 42)
            # Narrowing it down to the minimum leaves one body column.
            prefix(session, "99")
            session.send(b"\x18" + b"{")
            expect_separator(session, 77)
            session.send(b"\x18" + b"{")
            session.wait_for_region_text("minibuffer", "Cannot resize window")
            expect_separator(session, 77)
            session.quit()


@scenario(
    "v04_win_balance",
    commands=["split-window-below", "split-window-right", "enlarge-window", "balance-windows"],
)
def balance(binary):
    with tempfile.TemporaryDirectory(prefix="loom-win-") as directory:
        with Session(binary, [_write(directory)]) as session:
            session.wait_ready()
            split_below(session)
            prefix(session, "6")
            session.send(b"\x18" + b"^")
            expect_rows(session, [5, 22])
            session.send(b"\x18" + b"+")
            expect_rows(session, [11, 22])
            # Three windows side by side share the width evenly.
            session.send(b"\x18" + b"1")
            split_right(session)
            expect_separator(session, 39)
            split_right(session)
            session.wait_until(
                lambda screen: screen.text(0).count("│") == 2, what="two separators"
            )
            session.send(b"\x18" + b"+")
            session.wait_until(
                lambda screen: [i for i, c in enumerate(screen.text(0)) if c == "│"] == [26, 53],
                what="three equal columns",
            )
            session.assert_external_state(
                "separator columns",
                [i for i, c in enumerate(session.screen.text(0)) if c == "│"],
                [26, 53],
            )
            session.quit()


@scenario("v04_win_resize_keeps_ratio", commands=["split-window-below", "enlarge-window"])
def resize_keeps_ratio(binary):
    with tempfile.TemporaryDirectory(prefix="loom-win-") as directory:
        with Session(binary, [_write(directory)]) as session:
            session.wait_ready()
            split_below(session)
            prefix(session, "4")
            session.send(b"\x18" + b"^")
            expect_rows(session, [7, 22])
            # The upper window holds 8/23 of the area; the ratio survives a resize.
            session.resize(80, 47)
            expect_rows(session, [15, 45])
            session.resize(80, 24)
            expect_rows(session, [7, 22])
            session.quit()
