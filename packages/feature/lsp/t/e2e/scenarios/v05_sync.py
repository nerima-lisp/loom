"""OSC 8 file link in *Loom-Diagnostics* (FR-SYNC)."""

import os
import shlex
import shutil
import subprocess
import tempfile

from loom_e2e.registry import scenario
from loom_e2e.session import Session
from loom_e2e.terminal_output import links, settle
from loom_e2e.terminal_replies import TerminalReplies


def _nixd_command():
    command = shutil.which("nixd")
    if command:
        return command
    store_path = subprocess.check_output(
        ["nix", "eval", "--raw", "nixpkgs#nixd"], text=True
    ).strip()
    return os.path.join(store_path, "bin", "nixd")


@scenario("v05_sync_diagnostics", commands=["lsp-diagnostics"])
def diagnostics(binary):
    with tempfile.TemporaryDirectory(prefix="loom-sync-lsp-") as directory:
        root = os.path.realpath(directory)
        with open(os.path.join(root, "flake.nix"), "wb") as handle:
            handle.write(b"{}\n")
        with open(os.path.join(root, ".loom-lsp"), "w", encoding="utf-8") as handle:
            handle.write("exec " + shlex.quote(_nixd_command()) + "\n")
        path = os.path.join(root, "my main.nix")
        with open(path, "wb") as handle:
            handle.write(b"let\n  value = ;\nin\n  value\n")
        with Session(
            binary, [path], auto_probe=False, terminal=TerminalReplies.full(), columns=160
        ) as session:
            session.wait_ready()
            session.extended_command("lsp-start")
            session.wait_for_text("LSP command [RET for")
            session.key("RET")
            session.wait_for_text("Run discovered LSP command? Type yes: ")
            session.type("yes")
            session.key("RET")
            session.wait_for_text("LSP started.")
            session.wait_for_region_text("mode-line", "Diag:")
            settle(session)
            offset = len(session.output_bytes)
            session.extended_command("lsp-diagnostics")
            session.wait_for_text("LSP diagnostics refreshed.")
            session.wait_for_region_text("body", "Diagnostics for my main.nix")
            settle(session)
            found = [(t, x) for t, x, _ in links(session.output_bytes[offset:])]
            session.assert_external_state(
                "the heading links the diagnosed file", (path, "my main.nix") in found, True
            )
            session.extended_command("switch-to-buffer")
            session.wait_for_text("Switch to buffer: ")
            session.type("my main.nix")
            session.key("RET")
            session.wait_for_text("expected binding expression")
            session.extended_command("lsp-stop")
            session.wait_for_text("LSP stopped.")
            output, code = session.quit()
            session.observe_exit_code(code, expected=0)
            if code != 0:
                raise AssertionError(f"loom exited with {code}: {output!r}")
