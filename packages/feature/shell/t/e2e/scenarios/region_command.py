"""PTY coverage for shell-command-on-region."""

import os
import tempfile

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session


def _run_sort(session, replace=False):
    session.send(keys.ctrl("x") + b"h")
    if replace:
        session.send(keys.ctrl("u"))
    session.send(keys.meta("|"))
    session.wait_for_region_text("minibuffer", "Shell command on region: ")
    session.type("sort")
    session.key("RET")
    session.wait_for_region_text("body", "a", index=0)
    session.assert_screen_text("a", region="body", index=0, strip_right=True)
    session.assert_screen_text("b", region="body", index=1, strip_right=True)


def _fixture(directory):
    path = os.path.join(directory, "buffer.txt")
    with open(path, "wb") as handle:
        handle.write(b"b\na\n")
    return path


@scenario("v04_sh_sort_output", commands=["shell-command-on-region"])
def sort_output(binary):
    with tempfile.TemporaryDirectory(prefix="v04-sh-") as directory:
        path = _fixture(directory)
        with Session(binary, [path]) as session:
            session.wait_ready()
            _run_sort(session)
            session.assert_screen_text("*Shell Command Output*", match="contains", region="screen")
            session.assert_file_bytes(path, b"b\na\n")
            session.quit()


@scenario("v04_sh_sort_replace_undo", commands=["shell-command-on-region", "undo"])
def sort_replace_undo(binary):
    with tempfile.TemporaryDirectory(prefix="v04-sh-") as directory:
        path = _fixture(directory)
        with Session(binary, [path]) as session:
            session.wait_ready()
            _run_sort(session, replace=True)
            session.send(keys.ctrl("_"))
            session.wait_for_region_text("body", "b", index=0)
            session.assert_screen_text("b", region="body", index=0, strip_right=True)
            session.assert_screen_text("a", region="body", index=1, strip_right=True)
            session.save_buffer(path, b"b\na\n")
            session.quit()


@scenario("v04_sh_shell_prompt_history", commands=["shell-command-on-region"])
def shell_prompt_history(binary):
    with tempfile.TemporaryDirectory(prefix="v04-sh-") as directory:
        path = _fixture(directory)
        with Session(binary, [path]) as session:
            session.wait_ready()
            _run_sort(session)
            session.send(keys.ctrl("x") + b"h")
            session.send(keys.meta("|"))
            session.wait_for_region_text("minibuffer", "Shell command on region: ")
            session.type("s")
            session.wait_for_region_text("minibuffer", "Shell command on region: s")
            session.send(keys.meta("p"))
            session.wait_for_region_exact_text(
                "minibuffer", "Shell command on region: sort", strip_right=True
            )
            session.assert_screen_text(
                "Shell command on region: sort", region="minibuffer", strip_right=True
            )
            session.send(keys.meta("n"))
            session.wait_for_region_exact_text(
                "minibuffer", "Shell command on region: s", strip_right=True
            )
            session.assert_screen_text(
                "Shell command on region: s", region="minibuffer", strip_right=True
            )
            session.send(keys.ctrl("g"))
            session.quit()
