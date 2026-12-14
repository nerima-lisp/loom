"""Screen reconstruction of unsupported terminal sequences."""

import unittest

from loom_e2e.screen import Screen


class ScreenSequenceTests(unittest.TestCase):
    def test_sequences_survive_all_single_chunk_boundaries(self):
        sequences = (
            b"A\x1b[4:3mB\x1b[0mC",
            b"A\x1b_Gkitty-data\x1b\\BC",
            b"A\x1bPqsixel-data\x1b\\BC",
            b"A\x1b[1;4:3mB\x1b[0mC",
        )
        for sequence in sequences:
            for boundary in range(len(sequence) + 1):
                with self.subTest(sequence=sequence, boundary=boundary):
                    screen = Screen(columns=12, rows=2)
                    screen.feed(sequence[:boundary])
                    screen.feed(sequence[boundary:])
                    self.assertEqual(screen.text(0), "ABC         ")
                    self.assertEqual(screen.cell_attrs(0, 1)["bold"], sequence.startswith(b"A\x1b[1;"))


if __name__ == "__main__":
    unittest.main()
