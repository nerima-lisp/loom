"""Confirmation prompt acceptance scenarios."""

import os
import tempfile
import time

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session


@scenario("v03_f2_quit_discard", commands=["save-buffers-kill-terminal"])
def quit_discard(binary):
    with Session(binary, [], columns=120) as session:
        session.wait_ready()
        session.switch_to_scratch()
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
        _output, code = session.process.wait()
        session.assert_external_state("exit after discard", code, 0)


@scenario("v03_f2_kill_discard", commands=["kill-buffer"])
def kill_discard(binary):
    with Session(binary, [], columns=120) as session:
        session.wait_ready()
        session.switch_to_scratch()
        session.type("changed")
        session.send(keys.ctrl("x") + b"k")
        session.wait_for_region_text("minibuffer", "Kill buffer:")
        session.type("*scratch*")
        session.key("RET")
        prompt = "Discard changes to *scratch*? [d]iscard [c]ancel"
        session.wait_for_region_text("minibuffer", prompt)
        session.key("RET")
        session.wait_for_region_text("minibuffer", prompt + " Allowed keys: d, c")
        session.assert_screen_text("changed", match="contains", region="body")
        session.type("c")
        session.assert_screen_text("changed", match="contains", region="body")
        session.send(keys.ctrl("x") + keys.ctrl("c"))
        session.wait_for_region_text("minibuffer", prompt)
        session.type("d")
        _output, code = session.process.wait()
        session.assert_external_state("exit after discard", code, 0)


@scenario("v03_f2_parent", commands=["save-buffer"])
def parent_directory(binary):
    with tempfile.TemporaryDirectory(prefix="loom-f2-parent-") as directory:
        path = os.path.join(directory, "new", "file.txt")
        with Session(binary, [path], columns=120) as session:
            session.wait_ready()
            session.type("created")
            session.send(keys.ctrl("x") + keys.ctrl("s"))
            session.wait_for_region_text(
                "minibuffer", "Parent directory does not exist. Create it? [y]es [n]o"
            )
            session.type("x")
            session.wait_for_region_text(
                "minibuffer", "Allowed keys: y, n"
            )
            session.type("n")
            session.wait_for_region_text("minibuffer", "Save cancelled")
            session.assert_external_state("parent remains absent", os.path.exists(os.path.dirname(path)), False)
            session.send(keys.ctrl("x") + keys.ctrl("s"))
            session.wait_for_region_text(
                "minibuffer", "Parent directory does not exist. Create it? [y]es [n]o"
            )
            session.key("RET")
            session.wait_for_prompted_file(path, b"created", "Wrote ")
            session.assert_file_bytes(path, b"created")
            session.quit()


@scenario("v03_f2_overwrite", commands=["save-buffer"])
def overwrite(binary):
    with tempfile.TemporaryDirectory(prefix="loom-f2-overwrite-") as directory:
        path = os.path.join(directory, "file.txt")
        with open(path, "wb") as target:
            target.write(b"original\n")
        with Session(binary, [path], columns=120) as session:
            session.wait_ready()
            session.type("edit")
            session.wait_for_region_text("body", "editoriginal")
            with open(path, "wb") as target:
                target.write(b"external\n")
            session.send(keys.ctrl("x") + keys.ctrl("s"))
            prompt = "File changed on disk. [o]verwrite [c]ancel"
            session.wait_for_region_text("minibuffer", prompt)
            session.key("RET")
            session.wait_for_region_text("minibuffer", prompt + " Allowed keys: o, c")
            session.assert_file_bytes(path, b"external\n")
            session.type("c")
            session.wait_for_region_text("minibuffer", "Save cancelled")
            session.send(keys.ctrl("x") + keys.ctrl("s"))
            session.wait_for_region_text("minibuffer", prompt)
            session.type("o")
            session.wait_for_region_text("minibuffer", "Wrote ")
            session.assert_file_bytes(path, b"editoriginal\n")
            session.type("!")
            session.send(keys.ctrl("x") + keys.ctrl("c"))
            session.wait_for_region_text("minibuffer", "Save file.txt? [s]ave [d]iscard [c]ancel")
            session.type("d")


@scenario("v03_f2_revert", commands=["revert-buffer"])
def revert(binary):
    with tempfile.TemporaryDirectory(prefix="loom-f2-revert-") as directory:
        path = os.path.join(directory, "file.txt")
        with open(path, "wb") as target:
            target.write(b"original\n")
        with Session(binary, [path], columns=160) as session:
            session.wait_ready()
            session.type("edit")
            session.wait_for_region_text("body", "editoriginal")
            session.extended_command("revert-buffer")
            prompt = f"Discard local changes and revert {os.path.realpath(path)}? [r]evert [c]ancel"
            session.wait_for_region_text("minibuffer", prompt)
            session.key("RET")
            session.wait_for_region_text("minibuffer", prompt + " Allowed keys: r, c")
            session.assert_screen_text("editoriginal", match="contains", region="body")
            session.type("r")
            session.wait_for_region_text("minibuffer", "Reverted ")
            session.assert_screen_text("original", match="contains", region="body")
            session.quit()


@scenario("v03_f2_save_some", commands=["save-some-buffers"])
def save_some(binary):
    with tempfile.TemporaryDirectory(prefix="loom-f2-some-") as directory:
        path = os.path.join(directory, "file.txt")
        with open(path, "wb") as target:
            target.write(b"original\n")
        with Session(binary, [path], columns=160) as session:
            session.wait_ready()
            session.type("edit")
            session.wait_for_region_text("body", "editoriginal")
            session.send(keys.ctrl("x") + b"s")
            prompt = f"Save file {os.path.realpath(path)}? [y]es [n]o [!]all [q]uit"
            session.wait_for_region_text("minibuffer", prompt)
            session.type("x")
            session.wait_for_region_text("minibuffer", prompt + " Allowed keys: y, n, !, q")
            session.type("n")
            session.wait_for_region_text("minibuffer", "Saved 0 file(s)")
            session.assert_file_bytes(path, b"original\n")
            session.send(keys.ctrl("x") + b"s")
            session.wait_for_region_text("minibuffer", prompt)
            session.type("q")
            session.wait_for_region_text("minibuffer", "Saved 0 file(s)")
            session.assert_file_bytes(path, b"original\n")
            session.send(keys.ctrl("x") + b"s")
            session.wait_for_region_text("minibuffer", prompt)
            session.key("RET")
            session.wait_for_region_text("minibuffer", "Saved 1 file(s)")
            session.assert_file_bytes(path, b"editoriginal\n")
            session.type("!")
            session.send(keys.ctrl("x") + b"s")
            session.wait_for_region_text("minibuffer", prompt)
            session.type("!")
            session.wait_for_region_text("minibuffer", "Saved 1 file(s)")
            session.assert_file_bytes(path, b"edit!original\n")
            session.quit()


@scenario("v03_f2_reload", commands=["find-file", "switch-to-buffer"])
def reload_changed_file(binary):
    with tempfile.TemporaryDirectory(prefix="loom-f2-reload-") as directory:
        path = os.path.join(directory, "first.txt")
        alternate = os.path.join(directory, "second.txt")
        with open(path, "wb") as target:
            target.write(b"first\n")
        with open(alternate, "wb") as target:
            target.write(b"second\n")
        with Session(binary, [path], columns=160) as session:
            session.wait_ready()
            session.extended_command("find-file")
            session.wait_for_region_text("minibuffer", "Find file:")
            session.type(alternate)
            session.key("RET")
            session.wait_for_region_text("body", "second")
            with open(path, "wb") as target:
                target.write(b"external\n")
            session.send(keys.ctrl("x") + b"b")
            session.wait_for_region_text("minibuffer", "Switch to buffer:")
            session.type("first.txt")
            session.key("RET")
            prompt = f"File changed on disk. [r]eload (discard local edits), [k]eep, [c]ancel: {os.path.realpath(path)}"
            session.wait_for_region_text("minibuffer", prompt)
            session.key("RET")
            session.wait_for_region_text("minibuffer", prompt + " Allowed keys: r, k, c")
            session.assert_screen_text("second", match="contains", region="body")
            session.type("r")
            session.wait_for_region_text("body", "external")
            session.quit()


@scenario("v03_f2_recover", commands=["recover-file", "save-buffer"])
def recover(binary):
    with tempfile.TemporaryDirectory(prefix="loom-f2-recover-") as directory:
        path = os.path.join(directory, "file.txt")
        sidecar = os.path.join(directory, "#file.txt#")
        with open(path, "wb") as target:
            target.write(b"original\n")
        with open(sidecar, "wb") as target:
            target.write(b"recovered\n")
        now = int(time.time())
        os.utime(path, (now - 30, now - 30))
        os.utime(sidecar, (now, now))
        with Session(binary, [path], columns=160) as session:
            session.wait_ready()
            session.extended_command("recover-file")
            prompt = "Recover from auto-save (<1 min newer)? [r]ecover [d]iff [i]gnore"
            session.wait_for_region_text("minibuffer", prompt)
            session.type("x")
            session.wait_for_region_text("minibuffer", prompt + " Allowed keys: r, d, i")
            session.type("d")
            session.wait_for_text("+recovered")
            session.wait_for_region_text("minibuffer", prompt)
            session.type("i")
            session.assert_screen_text("original", match="contains", region="body")
            session.extended_command("recover-file")
            session.wait_for_region_text("minibuffer", prompt)
            session.key("RET")
            session.wait_for_region_text("body", "recovered")
            session.save_buffer(path, b"recovered\n")
            session.assert_file_bytes(path, b"recovered\n")
            session.quit()


@scenario("v03_f2_lsp", commands=["lsp-start", "save-buffers-kill-terminal"])
def lsp_confirmation(binary):
    with tempfile.TemporaryDirectory(prefix="loom-f2-lsp-") as directory:
        path = os.path.join(directory, "file.txt")
        config = os.path.join(directory, ".loom-lsp")
        marker = os.path.join(directory, "started")
        with open(path, "wb") as target:
            target.write(b"original\n")
        with open(config, "w", encoding="utf-8") as target:
            target.write(f"exec /usr/bin/touch {marker}\n")
        with Session(binary, [path], columns=160) as session:
            session.wait_ready()
            session.extended_command("lsp-start")
            session.wait_for_region_text("minibuffer", "LSP command [RET for")
            session.key("RET")
            prompt = "Run discovered LSP command? Type yes: "
            session.wait_for_region_text("minibuffer", prompt)
            session.type("ye")
            session.key("RET")
            session.wait_for_region_text("minibuffer", "LSP start cancelled.")
            session.assert_external_state("partial answer did not start command", os.path.exists(marker), False)
            session.extended_command("lsp-start")
            session.wait_for_region_text("minibuffer", "LSP command [RET for")
            session.key("RET")
            session.wait_for_region_text("minibuffer", prompt)
            session.type("yes")
            session.assert_external_state("command waits for RET", os.path.exists(marker), False)
            session.key("RET")
            session.wait_until(lambda _screen: os.path.exists(marker), what="LSP command to start")
            session.assert_external_state("full answer started command", os.path.exists(marker), True)
            session.type("edit")
            session.send(keys.ctrl("x") + keys.ctrl("c"))
            session.wait_for_region_text("minibuffer", "Save file.txt? [s]ave [d]iscard [c]ancel")
            session.type("d")
            _output, code = session.process.wait()
            session.assert_external_state("exit after discard", code, 0)
