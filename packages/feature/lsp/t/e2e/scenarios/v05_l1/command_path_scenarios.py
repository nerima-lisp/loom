"""Unicode line acceptance scenarios (FR-L1)."""

import json
import os
import tempfile
from pathlib import Path

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session
from loom_e2e.terminal_replies import TerminalReplies



def indent(binary):
    with tempfile.TemporaryDirectory(prefix="loom-l1-") as directory:
        path = os.path.join(directory, "indent.txt")
        with open(path, "w", encoding="utf-8") as stream:
            stream.write("        text\n")
        with Session(binary, [path], auto_probe=False, terminal=TerminalReplies(cursor_width=1)) as session:
            session.wait_ready()
            session.wait_for_text("text")
            session.assert_screen_text("│   │   text", match="contains", region="body", index=0)
            _output, code = session.quit()
            session.observe_exit_code(code, expected=0)


def _palette(binary, terminal, corner):
    with Session(binary, [], auto_probe=False, terminal=terminal) as session:
        session.wait_ready()
        session.send(keys.meta("x"))
        session.wait_for_text("M-x ")
        session.assert_external_state(
            "palette upper left corner",
            any(row.lstrip().startswith(corner) for row in session.screen.lines()),
            True,
        )
        session.send(keys.ctrl("g"))
        _output, code = session.quit()
        session.observe_exit_code(code, expected=0)



def palette_narrow(binary):
    _palette(binary, TerminalReplies(cursor_width=1), "╭")



def palette_silent(binary):
    _palette(binary, TerminalReplies(), "+")


_SERVER = r"""
import json
import os
import sys
import threading
import time

def send(message):
    data = json.dumps(dict(jsonrpc="2.0", **message)).encode()
    sys.stdout.buffer.write(b"Content-Length: " + str(len(data)).encode() + b"\r\n\r\n" + data)
    sys.stdout.buffer.flush()

def report_and_end_when_requested():
    while not os.path.exists(sys.argv[1]):
        time.sleep(0.02)
    send({"method": "$/progress", "params": {"token": "job", "value": {"kind": "report", "percentage": 50}}})
    while not os.path.exists(sys.argv[2]):
        time.sleep(0.02)
    send({"method": "$/progress", "params": {"token": "job", "value": {"kind": "end"}}})

while True:
    headers = {}
    while True:
        line = sys.stdin.buffer.readline()
        if not line:
            sys.exit(0)
        if line == b"\r\n":
            break
        name, value = line.decode().split(":", 1)
        headers[name.lower()] = value.strip()
    message = json.loads(sys.stdin.buffer.read(int(headers["content-length"])))
    method = message.get("method")
    if method == "initialize":
        send({"id": message["id"], "result": {"capabilities": {}}})
    elif method == "textDocument/didOpen":
        send({"method": "$/progress", "params": {"token": "job", "value": {"kind": "begin", "title": "Index"}}})
        threading.Thread(target=report_and_end_when_requested, daemon=True).start()
    elif method == "shutdown":
        send({"id": message["id"], "result": None})
    elif method == "exit":
        sys.exit(0)
"""



def progress(binary):
    import shlex
    import sys

    with tempfile.TemporaryDirectory(prefix="loom-l1-progress-") as directory:
        server = os.path.join(directory, "server.py")
        report = os.path.join(directory, "report")
        end = os.path.join(directory, "end")
        path = os.path.join(directory, "main.nix")
        with open(server, "w", encoding="utf-8") as stream:
            stream.write(_SERVER)
        with open(os.path.join(directory, ".loom-lsp"), "w", encoding="utf-8") as stream:
            stream.write("exec " + " ".join(map(shlex.quote, (sys.executable, server, report, end))) + "\n")
        with open(path, "w", encoding="utf-8") as stream:
            stream.write("1\n")
        with Session(binary, [path], auto_probe=False, terminal=TerminalReplies(cursor_width=1)) as session:
            session.wait_ready()
            session.extended_command("lsp-start")
            session.wait_for_text("LSP command [RET for")
            session.key("RET")
            session.wait_for_text("Run discovered LSP command? Type yes: ")
            session.type("yes")
            session.key("RET")
            session.wait_for_text("LSP started.")
            session.wait_for_region_text("mode-line", "[          ]")
            session.assert_screen_text("[          ]", match="contains", region="mode-line")
            open(report, "w").close()
            session.wait_for_region_text("mode-line", "█████")
            session.assert_screen_text("█████", match="contains", region="mode-line")
            open(end, "w").close()
            session.wait_until(lambda _screen: "█████" not in session.region_contents("mode-line"),
                               what="progress bar to disappear")
            session.assert_screen_text("█████", match="not_contains", region="mode-line")
            session.extended_command("lsp-stop")
            session.wait_for_text("LSP stopped.")
            _output, code = session.quit()
            session.observe_exit_code(code, expected=0)


_CASES = json.loads(Path(__file__).with_name("command-paths.json").read_text(encoding="utf-8"))
_RUNNERS = {
    "v05_l1_indent": indent,
    "v05_l1_palette_narrow": palette_narrow,
    "v05_l1_palette_silent": palette_silent,
    "v05_l1_progress": progress,
}
for case in _CASES["scenarios"]:
    scenario(case["name"], commands=case["commands"])(_RUNNERS[case["name"]])
