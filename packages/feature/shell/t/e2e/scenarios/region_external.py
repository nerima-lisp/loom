"""PTY coverage for external shell outcomes on a region."""

import os
import tempfile

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session


def _case(binary, outcome):
    with tempfile.TemporaryDirectory(prefix="v04-sh-") as directory:
        source = os.path.join(directory, "buffer.txt")
        marker = os.path.join(directory, "status.txt")
        with open(source, "wb") as handle:
            handle.write(b"input\n")
        scripts = {
            "success": "cat >/dev/null; code=0",
            "missing": "./v04-sh-missing-command 2>/dev/null; code=$?",
            "nonzero": "code=23",
            "interrupted": "sh -c 'kill -KILL $$' 2>/dev/null; code=$?",
        }
        expected = {"success": b"0", "missing": b"127", "nonzero": b"23", "interrupted": b"137"}[outcome]
        command = scripts[outcome] + "; printf %s \"$code\" > '" + marker + "'; exit \"$code\""
        with Session(binary, [source]) as session:
            session.wait_ready()
            session.send(keys.ctrl("x") + b"h")
            session.send(keys.meta("|"))
            session.wait_for_region_text("minibuffer", "Shell command on region: ")
            session.type(command)
            session.key("RET")
            session.wait_for_untraced_file(marker, expected)
            with open(marker, "rb") as handle:
                session.assert_external_state("shell exit status", handle.read(), expected)
            session.quit()


def _register(outcome):
    @scenario("v04_sh_shell_external_" + outcome, commands=["shell-command-on-region"])
    def run(binary):
        _case(binary, outcome)


for _outcome in ("success", "missing", "nonzero", "interrupted"):
    _register(_outcome)

@scenario("v04_sh_shell_failure_preserves_region", commands=["shell-command-on-region"])
def failure_preserves_region(binary):
    with tempfile.TemporaryDirectory(prefix="v04-sh-") as directory:
        source = os.path.join(directory, "buffer.txt")
        with open(source, "wb") as handle:
            handle.write(b"b\na\n")
        with Session(binary, [source]) as session:
            session.wait_ready()
            session.send(keys.ctrl("x") + b"h")
            session.send(keys.ctrl("u") + keys.meta("|"))
            session.wait_for_region_text("minibuffer", "Shell command on region: ")
            session.type("sort --bogus")
            session.key("RET")
            session.wait_for_region_text("minibuffer", "Shell command failed with exit code 2")
            session.assert_screen_text("Shell command failed with exit code 2", match="contains", region="minibuffer")
            session.assert_screen_text("*Shell Command Output*", match="contains", region="mode-line")
            session.send(keys.ctrl("x") + b"b")
            session.wait_for_region_text("minibuffer", "Switch to buffer: ")
            session.type("buffer.txt")
            session.key("RET")
            session.wait_for_region_text("mode-line", "buffer.txt")
            session.wait_for_region_exact_text("body", "b", index=0, strip_right=True)
            session.assert_screen_text("b", region="body", index=0, strip_right=True)
            session.assert_screen_text("a", region="body", index=1, strip_right=True)
            session.assert_file_bytes(source, b"b\na\n")
            session.quit()


def _ignore_input_success(binary, replace):
    with tempfile.TemporaryDirectory(prefix="v04-sh-") as directory:
        source = os.path.join(directory, "buffer.txt")
        with open(source, "wb") as handle:
            handle.write(b"b\na\n")
        with Session(binary, [source]) as session:
            session.wait_ready()
            session.send(keys.ctrl("x") + b"h")
            if replace:
                session.send(keys.ctrl("u"))
            session.send(keys.meta("|"))
            session.wait_for_region_text("minibuffer", "Shell command on region: ")
            session.type("echo hi")
            session.key("RET")
            session.wait_for_region_exact_text("body", "hi", index=0, strip_right=True)
            session.assert_screen_text("hi", region="body", index=0, strip_right=True)
            name = "buffer.txt" if replace else "*Shell Command Output*"
            session.assert_screen_text(name, match="contains", region="mode-line")
            if replace:
                session.save_buffer(source, b"hi\n")
            session.quit()


@scenario("v04_sh_shell_ignore_input_output", commands=["shell-command-on-region"])
def ignore_input_output(binary):
    _ignore_input_success(binary, False)


@scenario("v04_sh_shell_ignore_input_replace", commands=["shell-command-on-region"])
def ignore_input_replace(binary):
    _ignore_input_success(binary, True)


@scenario("v04_sh_shell_failure_output", commands=["shell-command-on-region"])
def failure_output(binary):
    with tempfile.TemporaryDirectory(prefix="v04-sh-") as directory:
        source = os.path.join(directory, "buffer.txt")
        with open(source, "wb") as handle:
            handle.write(b"input\n")
        with Session(binary, [source]) as session:
            session.wait_ready()
            session.send(keys.ctrl("x") + b"h")
            session.send(keys.meta("|"))
            session.wait_for_region_text("minibuffer", "Shell command on region: ")
            session.type("printf stdout; printf stderr >&2; exit 23")
            session.key("RET")
            session.wait_for_region_text("minibuffer", "Shell command failed with exit code 23")
            session.assert_screen_text("Shell command failed with exit code 23", match="contains", region="minibuffer")
            session.assert_screen_text("stdout", match="contains", region="body", index=None)
            session.assert_screen_text("stderr", match="contains", region="body", index=None)
            session.quit()

