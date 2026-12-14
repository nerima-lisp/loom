"""Reconstruct loom's terminal frame from raw PTY bytes via pyte."""

import pyte

from .layout import validate_dimensions


class Screen:
    def __init__(self, columns=80, rows=24):
        self.columns = columns
        self.rows = rows
        self._screen = pyte.Screen(columns, rows)
        # pyte otherwise keeps a pending wrap after cl-tty-kit's padded LF.
        # LNM clears that state before the next row is drawn.
        self._screen.set_mode(pyte.modes.LNM)
        self._stream = pyte.ByteStream(self._screen)
        self._escape_state = "text"
        self._escape_bytes = bytearray()

    def feed(self, data):
        output = bytearray()
        for byte in data:
            if self._escape_state == "text":
                if byte == 27:
                    self._escape_state = "escape"
                    self._escape_bytes = bytearray((byte,))
                else:
                    output.append(byte)
            elif self._escape_state == "escape":
                self._escape_bytes.append(byte)
                if byte == ord("["):
                    self._escape_state = "csi"
                elif byte in (ord("_"), ord("P")):
                    self._escape_state = "control"
                    self._escape_bytes.clear()
                else:
                    output.extend(self._escape_bytes)
                    self._escape_state = "text"
            elif self._escape_state == "csi":
                self._escape_bytes.append(byte)
                if 0x40 <= byte <= 0x7e:
                    sequence = bytes(self._escape_bytes)
                    if byte == ord("m"):
                        parts = sequence[2:-1].split(b";")
                        if b"4:3" in parts:
                            parts = [part for part in parts if part != b"4:3"]
                            sequence = b"\x1b[" + b";".join(parts) + b"m" if parts else b""
                    output.extend(sequence)
                    self._escape_state = "text"
            elif self._escape_state == "control":
                if byte == 27:
                    self._escape_state = "control_escape"
            elif self._escape_state == "control_escape":
                self._escape_state = "text" if byte == ord("\\") else "control"
        if output:
            self._stream.feed(bytes(output))

    def resize(self, columns, rows):
        validate_dimensions(columns, rows)
        self._screen.resize(lines=rows, columns=columns)
        self.columns = columns
        self.rows = rows

    def text(self, row):
        return self._screen.display[row]

    def cell_attrs(self, row, column):
        """Return the character and rendition attributes stored by pyte."""
        if not 0 <= row < self.rows:
            raise IndexError(f"screen row out of range: {row}")
        if not 0 <= column < self.columns:
            raise IndexError(f"screen column out of range: {column}")
        cell = self._screen.buffer[row][column]
        return {
            name: getattr(cell, name, None)
            for name in (
                "data",
                "fg",
                "bg",
                "bold",
                "italics",
                "underscore",
                "blink",
                "reverse",
                "strikethrough",
                "conceal",
            )
        }

    def lines(self):
        return list(self._screen.display)

    def has_content(self):
        return any(line.strip() for line in self._screen.display)

    @property
    def cursor(self):
        return (self._screen.cursor.y, self._screen.cursor.x)

    def find(self, substring):
        for row, line in enumerate(self._screen.display):
            column = line.find(substring)
            if column != -1:
                return (row, column)
        return None

    def dump(self):
        return "\n".join(f"{row:2d}: {line!r}" for row, line in enumerate(self._screen.display))
