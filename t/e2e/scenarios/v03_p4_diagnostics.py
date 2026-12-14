"""Inline LSP diagnostics and hover acceptance."""

import re
import sys

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session

from .lsp import _start, _supervised_server_fixture


_SERVER = r'''import json
import sys

def send(message):
    body = json.dumps(dict(jsonrpc="2.0", **message)).encode("utf-8")
    sys.stdout.buffer.write(b"Content-Length: " + str(len(body)).encode("ascii") + b"\r\n\r\n" + body)
    sys.stdout.buffer.flush()

while True:
    headers = {}
    while True:
        line = sys.stdin.buffer.readline()
        if not line:
            sys.exit(0)
        if line == b"\r\n":
            break
        name, value = line.decode("ascii").split(":", 1)
        headers[name.lower()] = value.strip()
    message = json.loads(sys.stdin.buffer.read(int(headers["content-length"])))
    method = message.get("method")
    if method == "initialize":
        send({"id": message["id"], "result": {"capabilities": {"hoverProvider": True, "completionProvider": {}}}})
    elif method == "textDocument/didOpen":
        uri = message["params"]["textDocument"]["uri"]
        diagnostics = [
            {"range": {"start": {"line": 0, "character": 0}, "end": {"line": 0, "character": 5}}, "severity": 1, "message": "first error\nmore detail"},
            {"range": {"start": {"line": 1, "character": 0}, "end": {"line": 1, "character": 4}}, "severity": 2, "message": "second warning"},
        ]
        send({"method": "textDocument/publishDiagnostics", "params": {"uri": uri, "diagnostics": diagnostics}})
    elif method == "textDocument/didChange":
        send({"method": "textDocument/publishDiagnostics", "params": {"uri": uri, "diagnostics": []}})
    elif method == "textDocument/completion":
        send({"id": message["id"], "result": [{"label": "completionCandidate"}]})
    elif method == "textDocument/hover":
        send({"id": message["id"], "result": {"contents": "hover content"}})
    elif method == "shutdown":
        send({"id": message["id"], "result": None})
    elif method == "exit":
        sys.exit(0)
'''


@scenario("v03_p4_diagnostics_hover", commands=["lsp-start", "lsp-hover-at-point", "lsp-stop"])
def diagnostics_hover(binary):
    directory, path, *_ = _supervised_server_fixture(
        [sys.executable, "-c", _SERVER], "main.ts", "alpha\nbeta\n", "v03-p4"
    )
    try:
        with Session(binary, [path]) as session:
            session.wait_ready()
            _start(session)
            session.wait_until(lambda screen: "first error" in screen.text(0), what="inline error summary")
            session.assert_external_state("error gutter", session.screen.text(0).lstrip().startswith("E"), True)
            session.assert_external_state("warning gutter", session.screen.text(1).lstrip().startswith("W"), True)
            session.assert_screen_text("second warning", match="contains", region="body")
            session.assert_screen_text("more detail", match="not_contains", region="body")
            session.assert_pty_output(session.output_bytes, b"4:3", match="contains")
            session.assert_external_state("underline color SGR", bool(re.search(rb"58;2;\d+;\d+;\d+", session.output_bytes)), True)
            session.extended_command("lsp-hover-at-point")
            session.wait_for_region_text("body", "hover content")
            session.assert_screen_text("hover content", match="contains", region="body")
            session.send(keys.ctrl("f"))
            session.wait_until(lambda screen: screen.find("hover content") is None, what="hover dismissed")
            session.assert_screen_text("hover content", match="not_contains", region="body")
            session.extended_command("lsp-completion-at-point")
            session.wait_for_region_text("body", "completionCandidate")
            session.assert_screen_text("hover content", match="not_contains", region="body")
            session.extended_command("lsp-hover-at-point")
            session.wait_for_region_text("body", "hover content")
            session.assert_screen_text("completionCandidate", match="not_contains", region="body")
            session.type("x")
            session.wait_until(lambda screen: "first error" not in screen.text(0) and "second warning" not in screen.text(1), what="diagnostics cleared")
            session.assert_external_state("error gutter cleared", session.screen.text(0).lstrip().startswith("E"), False)
            session.assert_external_state("warning gutter cleared", session.screen.text(1).lstrip().startswith("W"), False)
            session.assert_screen_text("first error", match="not_contains", region="body")
            session.assert_screen_text("second warning", match="not_contains", region="body")
            session.extended_command("lsp-stop")
            session.wait_for_text("LSP stopped.")
            session.quit()
    finally:
        directory.cleanup()
