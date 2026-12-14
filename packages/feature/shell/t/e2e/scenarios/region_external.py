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
