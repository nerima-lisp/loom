"""PNG images below Markdown and Org links (FR-L3)."""

import os
import re
import struct
import tempfile
import zlib

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session
from loom_e2e.terminal_output import settle
from loom_e2e.terminal_replies import TerminalReplies

COLUMNS = 100
KITTY_TRANSMIT = re.compile(rb"\x1b_Ga=T,f=32,s=(\d+),v=(\d+),")
SIXEL_START = b"\x1bPq"
RED = b"\xff\x00\x00\xff"


def _chunk(kind, data, *, crc=None):
    crc = zlib.crc32(kind + data) if crc is None else crc
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", crc)


def png(width, height, *, depth=8, pixel=RED, bad_crc=False):
    """A truecolor-with-alpha PNG whose every pixel is PIXEL."""
    header = struct.pack(">IIBBBBB", width, height, depth, 6, 0, 0, 0)
    raw = (b"\x00" + pixel * width) * height
    idat = zlib.compress(raw)
    idat_crc = zlib.crc32(b"IDAT" + idat) ^ 1 if bad_crc else None
    return (
        b"\x89PNG\r\n\x1a\n"
        + _chunk(b"IHDR", header)
        + _chunk(b"IDAT", idat, crc=idat_crc)
        + _chunk(b"IEND", b"")
    )


def png_adam7(width, height, *, pixel=RED):
    """An Adam7 interlaced truecolor-with-alpha PNG whose every pixel is PIXEL."""
    passes = ((0, 0, 8, 8), (4, 0, 8, 8), (0, 4, 4, 8), (2, 0, 4, 4), (0, 2, 2, 4), (1, 0, 2, 2), (0, 1, 1, 2))
    raw = b""
    for x0, y0, dx, dy in passes:
        pass_width = -(-(width - x0) // dx)
        pass_height = -(-(height - y0) // dy)
        if pass_width > 0 and pass_height > 0:
            raw += (b"\x00" + pixel * pass_width) * pass_height
    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 1)
    return (
        b"\x89PNG\r\n\x1a\n"
        + _chunk(b"IHDR", header)
        + _chunk(b"IDAT", zlib.compress(raw))
        + _chunk(b"IEND", b"")
    )


def png_gray(width, height, value=0x80):
    """An 8-bit grayscale PNG: small when inflated, four times larger as RGBA."""
    header = struct.pack(">IIBBBBB", width, height, 8, 0, 0, 0, 0)
    raw = (b"\x00" + bytes([value]) * width) * height
    return (
        b"\x89PNG\r\n\x1a\n"
        + _chunk(b"IHDR", header)
        + _chunk(b"IDAT", zlib.compress(raw))
        + _chunk(b"IEND", b"")
    )


def _quit(session):
    output, code = session.quit()
    session.observe_exit_code(code, expected=0)
    if code != 0:
        raise AssertionError(f"loom exited with {code}: {output!r}")


def _transmissions(data):
    return [(int(w), int(h)) for w, h in KITTY_TRANSMIT.findall(data)]


def _assert_no_image(session, data):
    session.assert_external_state("no kitty transmission", _transmissions(data), [])
    session.assert_external_state("no sixel image", SIXEL_START in data, False)


def _run(binary, terminal, document, files, check, *, name="doc.md"):
    """Open NAME holding DOCUMENT beside FILES, wait for the first frame to
    settle, and call CHECK(session, root, output)."""
    with tempfile.TemporaryDirectory(prefix="loom-l3-") as directory:
        root = os.path.realpath(directory)
        for relative, content in files.items():
            with open(os.path.join(root, relative), "wb") as handle:
                handle.write(content)
        path = os.path.join(root, name)
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(document)
        with Session(binary, [path], auto_probe=False, terminal=terminal, columns=COLUMNS) as session:
            session.wait_ready()
            session.wait_for_text(document.splitlines()[0])
            settle(session)
            check(session, root, session.output_bytes)
            _quit(session)


def _row_of(session, text):
    found = session.screen.find(text)
    if found is None:
        raise AssertionError(f"{text!r} is not on the screen:\n{session.screen.dump()}")
    return found[0]


def _assert_image_text_row(session, link_text, expected):
    row = _row_of(session, link_text)
    session.assert_screen_text(expected, match="contains", row=row + 1)


@scenario("v05_l3_kitty_markdown", commands=[])
def kitty_markdown(binary):
    def check(session, _root, data):
        session.assert_external_state(
            "one 2x2 kitty transmission after the probe query", _transmissions(data), [(2, 2)]
        )
        session.assert_external_state("no fallback text", "[image:" in session.screen.dump(), False)

    _run(binary, TerminalReplies.full(), "![dot](dot.png)\n", {"dot.png": png(2, 2)}, check)


@scenario("v05_l3_kitty_org", commands=[])
def kitty_org(binary):
    def check(session, _root, data):
        session.assert_external_state("one 2x2 kitty transmission", _transmissions(data), [(2, 2)])

    _run(
        binary, TerminalReplies.full(), "[[file:dot.png]]\n", {"dot.png": png(2, 2)}, check,
        name="doc.org",
    )


@scenario("v05_l3_sixel", commands=[])
def sixel(binary):
    def check(session, _root, data):
        session.assert_external_state("a sixel image is written", SIXEL_START in data, True)
        session.assert_external_state("no kitty transmission", _transmissions(data), [])

    _run(
        binary, TerminalReplies.full(kitty="error"), "![dot](dot.png)\n", {"dot.png": png(2, 2)},
        check,
    )


@scenario("v05_l3_no_response", commands=[])
def no_response(binary):
    def check(session, _root, data):
        _assert_image_text_row(session, "![dot](dot.png)", "[image: dot.png]")
        _assert_no_image(session, data)

    _run(binary, TerminalReplies(), "![dot](dot.png)\n", {"dot.png": png(2, 2)}, check)


@scenario("v05_l3_bad_crc", commands=[])
def bad_crc(binary):
    with tempfile.TemporaryDirectory(prefix="loom-l3-") as directory:
        root = os.path.realpath(directory)
        with open(os.path.join(root, "bad.png"), "wb") as handle:
            handle.write(png(2, 2, bad_crc=True))
        path = os.path.join(root, "doc.md")
        with open(path, "w", encoding="utf-8") as handle:
            handle.write("![bad](bad.png)\n")
        with Session(
            binary, [path], auto_probe=False, terminal=TerminalReplies.full(), columns=COLUMNS
        ) as session:
            session.wait_ready()
            session.wait_for_text("[image: bad.png]")
            settle(session)
            _assert_image_text_row(session, "![bad](bad.png)", "[image: bad.png]")
            _assert_no_image(session, session.output_bytes)
            session.type("still-alive")
            session.wait_for_text("still-alive")
            session.send(keys.ctrl("x") + keys.ctrl("s"))
            session.wait_for_text("Wrote")
            _quit(session)


@scenario("v05_l3_size_limit", commands=[])
def size_limit(binary):
    # 16-bit RGBA, 2049 x 1024: 16.8MB of scanlines but only 8.4MB of RGBA, so
    # the inflate bound rejects it and the pixel-count bound does not.
    huge = png(2049, 1024, depth=16, pixel=b"\x00" * 8)

    def check(session, _root, data):
        _assert_image_text_row(session, "![huge](huge.png)", "[image: huge.png]")
        _assert_no_image(session, data)

    _run(binary, TerminalReplies.full(), "![huge](huge.png)\n", {"huge.png": huge}, check)


@scenario("v05_l3_not_png", commands=[])
def not_png(binary):
    jpeg = b"\xff\xd8\xff\xe0\x00\x10JFIF\x00\x01\x01\x00\x00\x01\x00\x01\x00\x00"

    def check(session, _root, data):
        _assert_image_text_row(session, "![photo](photo.jpg)", "[image: photo.jpg]")
        _assert_image_text_row(session, "![gone](gone.png)", "[image: gone.png]")
        _assert_no_image(session, data)

    _run(
        binary, TerminalReplies.full(), "![photo](photo.jpg)\n![gone](gone.png)\n",
        {"photo.jpg": jpeg}, check,
    )


@scenario("v05_l3_rows", commands=[])
def rows(binary):
    document = "![big](big.png)\nafter-image-marker\n"
    files = {"big.png": png(64, 64)}

    def with_graphics(session, _root, data):
        session.assert_external_state("one 64x64 transmission", _transmissions(data), [(64, 64)])
        session.assert_external_state(
            "the next line starts 4 rows below the link line",
            _row_of(session, "after-image-marker") - _row_of(session, "![big](big.png)"),
            5,
        )

    def without_graphics(session, _root, _data):
        session.assert_external_state(
            "the next line starts below the [image: path] row",
            _row_of(session, "after-image-marker") - _row_of(session, "![big](big.png)"),
            2,
        )

    _run(binary, TerminalReplies.full(), document, files, with_graphics)
    _run(binary, TerminalReplies(), document, files, without_graphics)


@scenario("v05_l3_resave", commands=["save-buffer"])
def resave(binary):
    with tempfile.TemporaryDirectory(prefix="loom-l3-") as directory:
        root = os.path.realpath(directory)
        image = os.path.join(root, "dot.png")
        with open(image, "wb") as handle:
            handle.write(png(2, 2))
        path = os.path.join(root, "doc.md")
        with open(path, "w", encoding="utf-8") as handle:
            handle.write("![dot](dot.png)\n")
        with Session(
            binary, [path], auto_probe=False, terminal=TerminalReplies.full(), columns=COLUMNS
        ) as session:
            session.wait_ready()
            session.wait_for_text("![dot](dot.png)")
            settle(session)
            session.assert_external_state(
                "opening transmits the 2x2 image", _transmissions(session.output_bytes), [(2, 2)]
            )
            with open(image, "wb") as handle:
                handle.write(png(3, 3))
            offset = len(session.output_bytes)
            session.type("edit ")
            session.wait_for_text("edit ")
            settle(session)
            session.assert_external_state(
                "editing does not re-decode the replaced file",
                _transmissions(session.output_bytes[offset:]),
                [],
            )
            session.send(keys.ctrl("x") + keys.ctrl("s"))
            session.wait_for_text("Wrote")
            settle(session)
            session.assert_external_state(
                "saving decodes the replaced file again",
                _transmissions(session.output_bytes[offset:]),
                [(3, 3)],
            )
            _quit(session)


@scenario("v05_l3_interlaced", commands=[])
def interlaced(binary):
    def check(session, _root, data):
        session.assert_external_state(
            "an Adam7 PNG is decoded and transmitted as 5x3", _transmissions(data), [(5, 3)]
        )
        session.assert_external_state("no fallback text", "[image:" in session.screen.dump(), False)

    _run(
        binary, TerminalReplies.full(), "![adam](adam.png)\n", {"adam.png": png_adam7(5, 3)}, check
    )


@scenario("v05_l3_gray_limit", commands=[])
def gray_limit(binary):
    # 2049 x 2049 8-bit grayscale inflates to 4.2MB, under the 16MB limit, though
    # its RGBA form is 16.8MB. It is shrunk to 10 rows of 16 pixels.
    def check(session, _root, data):
        session.assert_external_state(
            "the grayscale PNG is shown, shrunk to 160x160", _transmissions(data), [(160, 160)]
        )

    _run(
        binary, TerminalReplies.full(), "![gray](gray.png)\n", {"gray.png": png_gray(2049, 2049)},
        check,
    )


PALETTE_DELETE_ALL = b"\x1b_Ga=d,d=A\x1b\\"


# The M-x palette is drawn over rows 5-18 from column 14; the image below
# line 4 covers rows 4-13 from column 0 to 24, so the palette lies over it.
OVERLAP_DOCUMENT = "one\ntwo\nthree\n![wide](wide.png)\n"
OVERLAP_FILES = {"wide.png": png(200, 160)}


@scenario("v05_l3_overlap_kitty", commands=["execute-extended-command"])
def overlap_kitty(binary):
    def kitty(session, _root, data):
        session.assert_external_state("shown at first", _transmissions(data), [(200, 160)])
        offset = len(session.output_bytes)
        session.send(keys.meta("x"))
        session.wait_for_text("M-x")
        settle(session)
        covered = session.output_bytes[offset:]
        session.assert_external_state("hidden under the palette", _transmissions(covered), [])
        session.assert_external_state(
            "the image already on screen is deleted", covered.count(PALETTE_DELETE_ALL), 1
        )
        offset = len(session.output_bytes)
        session.send(keys.ctrl("g"))
        settle(session)
        session.assert_external_state(
            "shown again when the palette closes",
            _transmissions(session.output_bytes[offset:]),
            [(200, 160)],
        )

    _run(binary, TerminalReplies.full(), OVERLAP_DOCUMENT, OVERLAP_FILES, kitty)


@scenario("v05_l3_overlap_sixel", commands=["execute-extended-command"])
def overlap_sixel(binary):
    def sixel(session, _root, data):
        session.assert_external_state("shown at first", SIXEL_START in data, True)
        offset = len(session.output_bytes)
        session.send(keys.meta("x"))
        session.wait_for_text("M-x")
        settle(session)
        session.assert_external_state(
            "not drawn under the palette", SIXEL_START in session.output_bytes[offset:], False
        )
        offset = len(session.output_bytes)
        session.send(keys.ctrl("g"))
        settle(session)
        session.assert_external_state(
            "drawn again when the palette closes", SIXEL_START in session.output_bytes[offset:], True
        )

    _run(binary, TerminalReplies.full(kitty="error"), OVERLAP_DOCUMENT, OVERLAP_FILES, sixel)
