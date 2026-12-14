"""Automatic session persistence across normal editor exits."""

import os
import tempfile

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session


def _open(session, path):
    session.send(keys.ctrl("x") + keys.ctrl("f"))
    session.wait_for_region_text("minibuffer", "Find file:")
    session.type(path)
    session.key("RET")


def _saved(session):
    path = os.path.join(session.home_dir, ".loom", "session", "last.sexp")
    session.assert_external_state("automatic session exists", os.path.isfile(path), True)
    return path


def _exit(session):
    _, code = session.quit()
    session.assert_external_state("normal exit", code, 0)

def _expect_wait(session, description, wait):
    try:
        wait()
    except TimeoutError as error:
        raise AssertionError(f"{description} did not happen: {error}") from error

@scenario("v03_sess_scratch_window", commands=["find-file", "split-window-below", "save-buffers-kill-terminal"])
def scratch_window(binary):
    with tempfile.TemporaryDirectory(prefix="loom-sess-") as directory:
        path = os.path.join(directory, "first.txt")
        with open(path, "w") as stream:
            stream.write("FIRST-LINE\n")
        with Session(binary) as session:
            session.wait_ready()
            session.extended_command("split-window-below")
            _open(session, path)
            session.wait_for_region_exact_text("screen", "FIRST-LINE", index=12)
            _exit(session)
            _saved(session)
            session.restart()
            session.wait_for_region_exact_text("screen", "FIRST-LINE", index=12)
            session.assert_external_state("two windows retained", session.screen.dump().count("*scratch*"), 1)
            session.assert_screen_text("Skipped", match="not_contains", region="minibuffer")
            session.assert_external_state("no startup notice", session.region_contents("minibuffer").strip(), "")
            _exit(session)


@scenario("v03_sess_missing_window", commands=["find-file", "split-window-below", "other-window", "save-buffers-kill-terminal"])
def missing_window(binary):
    with tempfile.TemporaryDirectory(prefix="loom-sess-") as directory:
        first = os.path.join(directory, "first.txt")
        second = os.path.join(directory, "second.txt")
        for path, contents in ((first, "FIRST-LINE\n"), (second, "SECOND-LINE\n")):
            with open(path, "w") as stream:
                stream.write(contents)
        with Session(binary) as session:
            session.wait_ready()
            _open(session, first)
            session.wait_for_region_text("body", "FIRST-LINE")
            session.extended_command("split-window-below")
            session.extended_command("other-window")
            _open(session, second)
            session.wait_for_region_text("body", "SECOND-LINE")
            _exit(session)
            _saved(session)
            os.unlink(second)
            session.restart()
            session.wait_for_region_exact_text("screen", "FIRST-LINE", index=12)
            _expect_wait(session, "session restart did not report the missing file", lambda: session.wait_for_region_exact_text("minibuffer", "Skipped 1 missing file(s)", strip_right=True))
            session.assert_external_state("missing window uses scratch", session.screen.dump().count("*scratch*"), 1)
            session.assert_screen_text("SECOND-LINE", match="not_contains", region="screen")
            _exit(session)


@scenario("v03_sess_all_missing", commands=["find-file", "split-window-below", "save-buffers-kill-terminal"])
def all_missing(binary):
    with tempfile.TemporaryDirectory(prefix="loom-sess-") as directory:
        path = os.path.join(directory, "gone.txt")
        with open(path, "w") as stream:
            stream.write("GONE-LINE\n")
        with Session(binary) as session:
            session.wait_ready()
            _open(session, path)
            session.wait_for_region_text("body", "GONE-LINE")
            session.extended_command("split-window-below")
            _exit(session)
            saved = _saved(session)
            before = open(saved, "rb").read()
            os.unlink(path)
            session.restart()
            _expect_wait(session, "session restart did not report the missing file", lambda: session.wait_for_region_exact_text("minibuffer", "Skipped 1 missing file(s)", strip_right=True))
            session.assert_external_state("one scratch window", session.screen.dump().count("*scratch*"), 1)
            session.assert_screen_text("GONE-LINE", match="not_contains", region="screen")
            session.assert_external_state("saved session unchanged at startup", open(saved, "rb").read(), before)
            _exit(session)


@scenario("v03_sess_disk_and_discard", commands=["find-file", "save-buffers-kill-terminal"])
def disk_and_discard(binary):
    with tempfile.TemporaryDirectory(prefix="loom-sess-") as directory:
        path = os.path.join(directory, "disk.txt")
        with open(path, "w") as stream:
            stream.write("ORIGINAL\n")
        with Session(binary) as session:
            session.wait_ready()
            _open(session, path)
            session.wait_for_region_text("body", "ORIGINAL")
            session.type("DISCARDED")
            session.send(keys.ctrl("x") + keys.ctrl("c"))
            _expect_wait(session, "discard confirmation prompt did not appear", lambda: session.wait_for_region_text("minibuffer", "[d]iscard"))
            session.type("d")
            _, code = session.process.wait()
            session.assert_external_state("discard exit", code, 0)
            saved = _saved(session)
            session.assert_external_state("no buffer text saved", b"DISCARDED" in open(saved, "rb").read(), False)
            with open(path, "w") as stream:
                stream.write("EXTERNAL\n")
            session.restart()
            _expect_wait(session, "restored buffer did not reload external disk contents", lambda: session.wait_for_region_text("body", "EXTERNAL"))
            session.assert_screen_text("DISCARDED", match="not_contains", region="screen")
            session.assert_screen_text("ORIGINAL", match="not_contains", region="screen")
            _exit(session)


@scenario("v03_sess_arguments_unchanged", commands=["find-file", "save-buffers-kill-terminal"])
def arguments_unchanged(binary):
    with tempfile.TemporaryDirectory(prefix="loom-sess-") as directory:
        first = os.path.join(directory, "first.txt")
        second = os.path.join(directory, "second.txt")
        for path, contents in ((first, "SAVED-FILE\n"), (second, "ARGUMENT-FILE\n")):
            with open(path, "w") as stream:
                stream.write(contents)
        with Session(binary) as session:
            session.wait_ready()
            _open(session, first)
            session.wait_for_region_text("body", "SAVED-FILE")
            _exit(session)
            saved = _saved(session)
            before = open(saved, "rb").read()
            stamp = os.stat(saved).st_mtime_ns
            session.arguments = [second]
            session.restart()
            _expect_wait(session, "argument file did not open after restart", lambda: session.wait_for_region_text("body", "ARGUMENT-FILE"))
            session.assert_screen_text("SAVED-FILE", match="not_contains", region="screen")
            _exit(session)
            session.assert_external_state("session bytes unchanged", open(saved, "rb").read(), before)
            session.assert_external_state("session timestamp unchanged", os.stat(saved).st_mtime_ns, stamp)
            session.arguments = [directory]
            session.restart()
            session.wait_ready()
            session.assert_screen_text("SAVED-FILE", match="not_contains", region="screen")
            _exit(session)
            session.assert_external_state("directory launch keeps bytes", open(saved, "rb").read(), before)
            session.assert_external_state("directory launch keeps timestamp", os.stat(saved).st_mtime_ns, stamp)


@scenario("v03_sess_invalid_reader", commands=["switch-to-buffer", "save-buffers-kill-terminal"])
def invalid_reader(binary):
    with Session(binary) as session:
        session.wait_ready()
        _exit(session)
        path = os.path.join(session.home_dir, ".loom", "session", "last.sexp")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as stream:
            stream.write("(")
        session.restart()
        session.wait_ready()
        session.switch_to_scratch()
        session.assert_external_state("one scratch window", session.screen.dump().count("*scratch*"), 1)
        session.send(keys.ctrl("x") + b"b")
        session.wait_for_region_text("minibuffer", "Switch to buffer:")
        session.type("*Messages*")
        session.key("RET")
        session.wait_for_region_text("body", "Cannot restore session:")
        _exit(session)


@scenario("v03_sess_two_files_point", commands=["find-file", "split-window-below", "other-window", "set-mark-command", "exchange-point-and-mark", "next-line", "forward-char", "save-buffers-kill-terminal"])
def two_files_point(binary):
    with tempfile.TemporaryDirectory(prefix="loom-sess-") as directory:
        first = os.path.join(directory, "first.txt")
        second = os.path.join(directory, "second.txt")
        with open(first, "w") as stream:
            stream.write("FIRST-LINE\nSECOND-ROW\n")
        with open(second, "w") as stream:
            stream.write("OTHER-FILE\n")
        with Session(binary) as session:
            session.wait_ready()
            _open(session, first)
            session.wait_for_region_text("body", "FIRST-LINE")
            session.extended_command("set-mark-command")
            session.send(keys.ctrl("n"))
            session.wait_for_region_cursor("body", 0, index=1)
            session.extended_command("split-window-below")
            session.extended_command("other-window")
            _open(session, second)
            session.wait_for_text("OTHER-FILE")
            session.send(keys.ctrl("f") + keys.ctrl("f"))
            _exit(session)
            saved = _saved(session)
            session.assert_external_state("first body absent from saved file", b"FIRST-LINE" in open(saved, "rb").read(), False)
            with open(first, "w") as stream:
                stream.write("EXTERNAL!!\nSECOND-ROW\n")
            session.restart()
            session.wait_for_region_exact_text("screen", "OTHER-FILE", index=0)
            _expect_wait(session, "restart did not reload changed first-file contents", lambda: session.wait_for_region_exact_text("screen", "EXTERNAL!!", index=12))
            session.wait_for_region_cursor("body", 2, index=0)
            session.assert_screen_text("FIRST-LINE", match="not_contains", region="screen")
            session.assert_screen_text("Skipped", match="not_contains", region="minibuffer")
            session.assert_external_state("no startup notice", session.region_contents("minibuffer").strip(), "")
            session.extended_command("other-window")
            session.wait_for_region_cursor("body", 0, index=13)
            session.extended_command("exchange-point-and-mark")
            session.wait_for_region_cursor("body", 0, index=12)
            _exit(session)


@scenario("v03_sess_option_only", commands=["find-file", "save-buffers-kill-terminal"])
def option_only(binary):
    with tempfile.TemporaryDirectory(prefix="loom-sess-") as directory:
        path = os.path.join(directory, "file.txt")
        with open(path, "w") as stream:
            stream.write("OPTION-RESTORE\n")
        with Session(binary) as session:
            session.wait_ready()
            _open(session, path)
            session.wait_for_region_text("body", "OPTION-RESTORE")
            _exit(session)
            saved = _saved(session)
            before = open(saved, "rb").read()
            session.arguments = ["--no-init"]
            session.restart()
            session.wait_for_region_text("body", "OPTION-RESTORE")
            session.assert_screen_text("Skipped", match="not_contains", region="minibuffer")
            session.assert_external_state("no startup notice", session.region_contents("minibuffer").strip(), "")
            session.send(keys.ctrl("f"))
            session.wait_for_region_cursor("body", 1)
            _exit(session)
            session.assert_external_state("option-only exit saves point", open(saved, "rb").read() != before, True)


@scenario("v03_sess_replaced_by_directory", commands=["find-file", "split-window-below", "other-window", "save-buffers-kill-terminal"])
def replaced_by_directory(binary):
    with tempfile.TemporaryDirectory(prefix="loom-sess-") as directory:
        first = os.path.join(directory, "first.txt")
        second = os.path.join(directory, "second.txt")
        for path, contents in ((first, "FIRST-LINE\n"), (second, "SECOND-LINE\n")):
            with open(path, "w") as stream:
                stream.write(contents)
        with Session(binary) as session:
            session.wait_ready()
            _open(session, first)
            session.wait_for_region_text("body", "FIRST-LINE")
            session.extended_command("split-window-below")
            session.extended_command("other-window")
            _open(session, second)
            session.wait_for_region_text("body", "SECOND-LINE")
            _exit(session)
            _saved(session)
            os.unlink(second)
            os.mkdir(second)
            session.restart()
            session.wait_for_region_exact_text("screen", "FIRST-LINE", index=12)
            _expect_wait(session, "session restart did not report the replaced file", lambda: session.wait_for_region_exact_text("minibuffer", "Skipped 1 missing file(s)"))
            session.assert_external_state("replaced window uses scratch", session.screen.dump().count("*scratch*"), 1)
            session.assert_screen_text("SECOND-LINE", match="not_contains", region="screen")
            _exit(session)


@scenario("v03_sess_literal_filename", commands=["find-file", "save-buffers-kill-terminal"])
def literal_filename(binary):
    with tempfile.TemporaryDirectory(prefix="loom-sess-") as directory:
        path = os.path.join(directory, "[id].txt")
        with open(path, "w") as stream:
            stream.write("WILD-CONTENT\n")
        with Session(binary) as session:
            session.wait_ready()
            _open(session, path)
            session.wait_for_region_text("body", "WILD-CONTENT")
            _exit(session)
            _saved(session)
            session.restart()
            session.wait_for_region_text("body", "WILD-CONTENT")
            session.assert_screen_text("Skipped", match="not_contains", region="minibuffer")
            _exit(session)


@scenario("v03_sess_unreadable", commands=["find-file", "split-window-below", "other-window", "save-buffers-kill-terminal"])
def unreadable(binary):
    with tempfile.TemporaryDirectory(prefix="loom-sess-") as directory:
        first = os.path.join(directory, "first.txt")
        second = os.path.join(directory, "second.txt")
        for path, content in ((first, "FIRST-LINE\n"), (second, "SECOND-LINE\n")):
            with open(path, "w") as stream:
                stream.write(content)
        with Session(binary) as session:
            session.wait_ready()
            _open(session, first)
            session.wait_for_region_text("body", "FIRST-LINE")
            session.extended_command("split-window-below")
            session.extended_command("other-window")
            _open(session, second)
            session.wait_for_region_text("body", "SECOND-LINE")
            _exit(session)
            os.chmod(first, 0)
            try:
                session.restart()
                _expect_wait(session, "session restart did not report the missing file", lambda: session.wait_for_region_exact_text("minibuffer", "Skipped 1 missing file(s)", strip_right=True))
                session.assert_screen_text("SECOND-LINE", match="contains", region="screen")
                session.assert_external_state("unreadable window uses scratch", session.screen.dump().count("*scratch*"), 1)
                _exit(session)
            finally:
                os.chmod(first, 0o600)
