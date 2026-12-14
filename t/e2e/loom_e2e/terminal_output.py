"""Read the escape sequences loom wrote to the terminal, not the screen they drew."""

import re
import time
from urllib.parse import unquote

SYNC_BEGIN = b"\x1b[?2026h"
SYNC_END = b"\x1b[?2026l"

_SYNC = re.compile(rb"\x1b\[\?2026[hl]")
_LINK = re.compile(
    rb"\x1b\]8;;(?P<uri>[^\x1b\x07]+)\x1b\\(?P<text>.*?)\x1b\]8;;\x1b\\", re.S
)
_CONTROL = re.compile(rb"\x1b\[[0-9;?]*[A-Za-z]")


def settle(session, quiet=0.3):
    """Pump the session until loom has written nothing for QUIET seconds."""
    last = time.monotonic()
    while time.monotonic() - last < quiet:
        if session.pump(0.05):
            last = time.monotonic()


def sync_markers(data):
    """Return the DEC 2026 begin and end sequences in DATA, in order."""
    return _SYNC.findall(data)


def links(data):
    """Return (path, text) for each OSC 8 file link in DATA.

    PATH is the percent-decoded file:// target; TEXT is the linked cells with
    cursor and style sequences removed.
    """
    found = []
    for match in _LINK.finditer(data):
        uri = match.group("uri").decode("ascii")
        text = _CONTROL.sub(b"", match.group("text")).decode("utf-8")
        found.append((unquote(uri[len("file://"):]), text, uri))
    return found
