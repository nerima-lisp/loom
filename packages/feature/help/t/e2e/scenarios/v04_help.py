from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session


@scenario("v04_help_apropos", commands=["apropos-command"])
def apropos(binary):
    with Session(binary, []) as session:
        session.wait_ready()
        session.send(keys.ctrl("h") + b"a")
        session.wait_for_region_text("minibuffer", "Apropos command: ")
        session.type("window")
        session.key("RET")
        session.wait_for_text("split-window-below")
        session.assert_screen_text("split-window-below", match="contains", region="body", index=None)
        session.wait_for_text("*Apropos*")
        session.assert_screen_text("*Apropos*", match="contains", region="screen")
        output, code = session.quit()
        if code != 0:
            raise AssertionError(f"editor exited with {code}: {output!r}")


@scenario("v04_help_apropos_prompts", commands=["apropos-command"])
def apropos_prompts(binary):
    with Session(binary, []) as session:
        session.wait_ready()
        for value, ending in [("window", "RET"), ("window", "C-g"), ("", "RET"), ("window", "TAB")]:
            session.send(keys.ctrl("h") + b"a")
            session.wait_for_region_text("minibuffer", "Apropos command: ")
            session.type(value)
            if ending == "C-g":
                session.send(keys.ctrl("g"))
            else:
                session.key(ending)
            if ending == "C-g":
                session.wait_for_region_text("minibuffer", "Quit")
                session.assert_screen_text("Quit", match="contains", region="minibuffer")
            else:
                if ending == "TAB":
                    session.key("RET")
                session.wait_for_text("*Apropos*")
                session.assert_screen_text("*Apropos*", match="contains", region="screen")
        session.send(keys.ctrl("h") + b"a")
        session.wait_for_region_text("minibuffer", "Apropos command: ")
        session.send(keys.meta("p"))
        session.wait_for_region_text("minibuffer", "Apropos command: window")
        session.assert_screen_text("Apropos command: window", match="contains", region="minibuffer")
        session.send(keys.ctrl("g"))
        output, code = session.quit()
        if code != 0:
            raise AssertionError(f"editor exited with {code}: {output!r}")


@scenario("v04_help_description", commands=["apropos-command"])
def apropos_description(binary):
    with Session(binary, []) as session:
        session.wait_ready()
        session.send(keys.ctrl("h") + b"a")
        session.wait_for_region_text("minibuffer", "Apropos command: ")
        session.type("stacking top/bottom")
        session.key("RET")
        session.wait_for_text("split-window-below")
        session.assert_screen_text("split-window-below", match="contains", region="body", index=None)
        output, code = session.quit()
        if code != 0:
            raise AssertionError(f"editor exited with {code}: {output!r}")


@scenario("v04_help_messages", commands=["view-echo-area-messages"])
def messages(binary):
    with Session(binary, []) as session:
        session.wait_ready()
        session.send(keys.ctrl("h") + b"e")
        session.wait_for_text("*Messages*")
        session.assert_screen_text("*Messages*", match="contains", region="screen")
        session.assert_screen_text("*Loom*", match="contains", region="screen")
        output, code = session.quit()
        if code != 0:
            raise AssertionError(f"editor exited with {code}: {output!r}")
