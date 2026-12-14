"""Confirmation prompt acceptance scenarios."""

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
