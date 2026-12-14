"""Confirmation prompt acceptance scenarios."""

import os
import tempfile

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session


@scenario("v03_f2_quit_discard", commands=["save-buffers-kill-terminal"])
def quit_discard(binary):
    with Session(binary, [], columns=120) as session:
        session.wait_ready()
        session.type("changed")
        session.send(keys.ctrl("x") + keys.ctrl("c"))
        prompt = "Discard changes to *scratch*? [d]iscard [c]ancel"
        session.wait_for_region_text("minibuffer", prompt)
        session.key("RET")
        session.wait_for_region_text("minibuffer", prompt + " Allowed keys: d, c")
        session.assert_screen_text("changed", match="contains", region="body")
        session.send(keys.ctrl("g"))
        session.wait_for_region_text("minibuffer", "Quit")
        session.send(keys.ctrl("x") + keys.ctrl("c"))
        session.wait_for_region_text("minibuffer", prompt)
        session.type("d")


@scenario("v03_f2_kill_discard", commands=["kill-buffer"])
def kill_discard(binary):
    with Session(binary, [], columns=120) as session:
        session.wait_ready()
        session.type("changed")
        session.send(keys.ctrl("x") + b"k")
        session.wait_for_region_text("minibuffer", "Kill buffer:")
        session.type("*scratch*")
        session.key("RET")
        prompt = "Discard changes to *scratch*? [d]iscard [c]ancel"
        session.wait_for_region_text("minibuffer", prompt)
        session.key("RET")
        session.wait_for_region_text("minibuffer", prompt + " Allowed keys: d, c")
        session.assert_screen_text("changed", match="contains", region="body")
        session.type("c")
        session.assert_screen_text("changed", match="contains", region="body")
        session.send(keys.ctrl("x") + keys.ctrl("c"))
        session.wait_for_region_text("minibuffer", prompt)
        session.type("d")


@scenario("v03_f2_parent", commands=["save-buffer"])
def parent_directory(binary):
    with tempfile.TemporaryDirectory(prefix="loom-f2-parent-") as directory:
        path = os.path.join(directory, "new", "file.txt")
        with Session(binary, [path], columns=120) as session:
            session.wait_ready()
            session.type("created")
            session.send(keys.ctrl("x") + keys.ctrl("s"))
            session.wait_for_region_text(
                "minibuffer", "Parent directory does not exist. Create it? [y]es [n]o"
            )
            session.key("RET")
            session.wait_for_prompted_file(path, b"created", "Wrote ")
            session.assert_file_bytes(path, b"created")
            session.quit()
