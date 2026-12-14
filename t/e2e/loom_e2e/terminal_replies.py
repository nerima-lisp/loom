"""A scripted terminal that answers loom's startup capability queries.

``TerminalReplies`` watches the bytes loom writes, recognises each query, and
writes the matching report back after ``delay`` seconds. A query whose reply is
``None`` is left unanswered, so one object describes a silent terminal, a slow
one, or one that answers only some queries.
"""

import re
import time

_QUERY = re.compile(
    rb"(?P<osc11>\x1b\]11;\?(?:\x07|\x1b\\))"
    rb"|(?P<cpr>\x1b\[6n)"
    rb"|(?P<kitty>\x1b_Gi=(?P<kitty_id>[0-9]+),[^\x1b]*a=q[^\x1b]*\x1b\\)"
    rb"|(?P<decrqm>\x1b\[\?2026\$p)"
    rb"|(?P<da1>\x1b\[c)"
)


class TerminalReplies:
    """Reply policy for loom's startup probe.

    background: ``rrrr/gggg/bbbb`` bytes for OSC 11, or None for no reply.
    cursor_width: columns the ambiguous-width character occupies, or None.
    mode_2026: DECRPM state digit (0 to 4) for mode 2026, or None.
    kitty: "ok" or "error" for the kitty graphics query, or None.
    da1: DA1 parameter bytes such as ``b"1;2"`` or ``b"62;4"``, or None.
    delay: seconds between loom's query and the reply.
    split: deliver the replies as two writes cut in the middle of the payload,
        ``split_gap`` seconds apart.
    """

    def __init__(
        self, *, background=None, cursor_width=None, mode_2026=None,
        kitty=None, da1=None, delay=0.0, split=False, split_gap=0.02,
    ):
        self.background = background
        self.cursor_width = cursor_width
        self.mode_2026 = mode_2026
        self.kitty = kitty
        self.da1 = da1
        self.delay = delay
        self.split = split
        self.split_gap = split_gap
        self.reset()

    @classmethod
    def full(cls, **overrides):
        """A terminal that answers every query with a supporting reply."""
        options = dict(
            background=b"0000/0000/0000", cursor_width=1, mode_2026=2,
            kitty="ok", da1=b"62;4",
        )
        options.update(overrides)
        return cls(**options)

    def reset(self):
        self._seen = bytearray()
        self._scanned = 0
        self._pending = []
        self.queries = []

    def _reply(self, match):
        if match.group("osc11") and self.background is not None:
            return b"\x1b]11;rgb:" + self.background + b"\x1b\\"
        if match.group("cpr") and self.cursor_width is not None:
            return b"\x1b[1;%dR" % (self.cursor_width + 1)
        if match.group("kitty") and self.kitty is not None:
            identifier = match.group("kitty_id")
            text = b"OK" if self.kitty == "ok" else b"ENOTSUPPORTED:no graphics"
            return b"\x1b_Gi=" + identifier + b";" + text + b"\x1b\\"
        if match.group("decrqm") and self.mode_2026 is not None:
            return b"\x1b[?2026;%d$y" % self.mode_2026
        if match.group("da1") and self.da1 is not None:
            return b"\x1b[?" + self.da1 + b"c"
        return b""

    def process(self, data, write, now=None):
        """Scan DATA from loom, queue replies, and write those that are due."""
        now = time.monotonic() if now is None else now
        if data:
            self._seen.extend(data)
            payload = b""
            end = self._scanned
            for match in _QUERY.finditer(self._seen, self._scanned):
                self.queries.append(match.lastgroup)
                payload += self._reply(match)
                end = match.end()
            self._scanned = end
            if payload:
                due = now + self.delay
                if self.split:
                    middle = len(payload) // 2
                    self._pending.append((due, payload[:middle]))
                    self._pending.append((due + self.split_gap, payload[middle:]))
                else:
                    self._pending.append((due, payload))
        ready = [item for item in self._pending if item[0] <= now]
        self._pending = [item for item in self._pending if item[0] > now]
        for _due, chunk in ready:
            write(chunk)
