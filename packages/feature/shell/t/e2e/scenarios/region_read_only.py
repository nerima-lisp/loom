"""PTY coverage for a shell replacement in a read-only buffer."""

import os
import tempfile

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session


@scenario("v04_sh_shell_mutation_read_only", commands=["shell-command-on-region"])
def shell_region_read_only(binary):
    with tempfile.TemporaryDirectory(prefix="v04-sh-") as directory:
        path = os.path.join(directory, "buffer.txt")
        with open(path, "wb") as handle:
            handle.write(b"b\na\n")
        with Session(binary, [path]) as session:
            session.wait_ready()
            session.send(keys.ctrl("x") + b"h")
            session.extended_command("toggle-read-only")
            session.wait_for_region_text("minibuffer", "Buffer is read-only")
            before = session.command_trace_count()
            session.send(keys.ctrl("u") + keys.meta("|"))
            session.wait_for_command_completion("shell-command-on-region", route="key", after=before)
            session.wait_for_region_text("minibuffer", "Buffer is read-only")
            session.assert_screen_text("b", region="body", index=0, strip_right=True)
            session.assert_file_bytes(path, b"b\na\n")
            session.quit()
