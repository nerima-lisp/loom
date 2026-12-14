"""PTY coverage for cycling dynamic abbreviation candidates."""

import os
import tempfile

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session


@scenario("v04_sh_dabbrev_cycle", commands=["dabbrev-expand"])
def dabbrev_cycle(binary):
    with tempfile.TemporaryDirectory(prefix="v04-sh-") as directory:
        path = os.path.join(directory, "buffer.txt")
        with open(path, "wb") as handle:
            handle.write(b"alpha alphabet al")
        with Session(binary, [path]) as session:
            session.wait_ready()
            session.send(keys.meta(">"))
            session.send(keys.meta("/"))
            session.wait_for_region_text("body", "alpha alphabet alphabet", index=0)
            session.assert_screen_text("alpha alphabet alphabet", region="body", index=0, strip_right=True)
            session.send(keys.meta("/"))
            session.wait_for_region_exact_text("body", "alpha alphabet alpha", index=0, strip_right=True)
            session.assert_screen_text("alpha alphabet alpha", region="body", index=0, strip_right=True)
            session.save_buffer(path, b"alpha alphabet alpha")
            session.quit()


@scenario("v04_sh_dabbrev_order", commands=["dabbrev-expand"])
def dabbrev_order(binary):
    with tempfile.TemporaryDirectory(prefix="v04-sh-") as directory:
        path = os.path.join(directory, "buffer.txt")
        other = os.path.join(directory, "other.txt")
        with open(path, "wb") as handle:
            handle.write(b"alpha al almond")
        with open(other, "wb") as handle:
            handle.write(b"albatross")
        with Session(binary, [path]) as session:
            session.wait_ready()
            session.send(keys.ctrl("x") + keys.ctrl("f"))
            session.wait_for_region_text("minibuffer", "Find file: ")
            session.type(other)
            session.key("RET")
            session.wait_for_region_text("body", "albatross", index=0)
            session.send(keys.ctrl("x") + b"b")
            session.wait_for_region_text("minibuffer", "Switch to buffer: ")
            session.type("buffer.txt")
            session.key("RET")
            session.wait_for_region_text("body", "alpha al almond", index=0)
            session.send(keys.meta("<") + keys.ctrl("f") * 8)
            for expected in ("alpha alpha almond", "alpha almond almond", "alpha albatross almond"):
                session.send(keys.meta("/"))
                session.wait_for_region_exact_text("body", expected, index=0, strip_right=True)
                session.assert_screen_text(expected, region="body", index=0, strip_right=True)
            session.save_buffer(path, b"alpha albatross almond")
            session.quit()
