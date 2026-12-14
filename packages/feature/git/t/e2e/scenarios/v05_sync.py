"""OSC 8 file links in *Loom-Git-Status* (FR-SYNC)."""

import os
import subprocess
import tempfile

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session
from loom_e2e.terminal_output import SYNC_BEGIN, SYNC_END, links, settle, sync_markers
from loom_e2e.terminal_replies import TerminalReplies


@scenario("v05_sync_git_status", commands=["git-status"])
def git_status(binary):
    with tempfile.TemporaryDirectory(prefix="loom-sync-git-") as directory:
        root = os.path.realpath(directory)
        subprocess.run(["git", "init", "-q", root], check=True)
        tracked = os.path.join(root, "tracked.txt")
        with open(tracked, "wb") as handle:
            handle.write(b"tracked\n")
        untracked = os.path.join(root, "new file.txt")
        with open(untracked, "wb") as handle:
            handle.write(b"untracked\n")
        with Session(
            binary, [tracked], auto_probe=False, terminal=TerminalReplies.full(), columns=160
        ) as session:
            session.wait_ready()
            settle(session)
            offset = len(session.output_bytes)
            session.send(keys.ctrl("x") + keys.text("g"))
            session.wait_for_text("Untracked")
            session.wait_for_text("new file.txt")
            settle(session)
            data = session.output_bytes[offset:]
            found = [(t, x) for t, x, _ in links(data)]
            session.assert_external_state("status lists the untracked file as a link", (untracked, "new file.txt") in found, True)
            session.assert_external_state("status lists the tracked file as a link", (tracked, "tracked.txt") in found, True)
            markers = sync_markers(data)
            session.assert_external_state(
                "every frame is enclosed",
                bool(markers) and markers == [SYNC_BEGIN, SYNC_END] * (len(markers) // 2),
                True,
            )
            output, code = session.quit()
            session.observe_exit_code(code, expected=0)
            if code != 0:
                raise AssertionError(f"loom exited with {code}: {output!r}")
