"""Completion selection acceptance scenarios."""

import os
import tempfile

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session


@scenario("v03_p3_find_file_selection", commands=["find-file"])
def find_file_selection(binary):
    with tempfile.TemporaryDirectory(prefix="loom-p3-") as directory:
        candidate = os.path.join(directory, "foo.lisp")
        with open(candidate, "w", encoding="utf-8") as source:
            source.write("selected candidate\n")
        with Session(binary, []) as session:
            session.wait_ready()
            session.send(keys.ctrl("x") + keys.ctrl("f"))
            session.wait_for_region_text("minibuffer", "Find file:")
            session.type(os.path.join(directory, "foo"))
            session.key("RET")
            session.wait_for_region_text("body", "selected candidate")
            session.quit()


@scenario("v03_p3_find_file_literal", commands=["find-file"])
def find_file_literal(binary):
    with tempfile.TemporaryDirectory(prefix="loom-p3-") as directory:
        candidate = os.path.join(directory, "foo.lisp")
        with open(candidate, "w", encoding="utf-8") as source:
            source.write("existing candidate\n")
        with Session(binary, []) as session:
            session.wait_ready()
            session.send(keys.ctrl("x") + keys.ctrl("f"))
            session.wait_for_region_text("minibuffer", "Find file:")
            session.type(os.path.join(directory, "foo"))
            session.send(keys.meta("\r"))
            session.wait_until(
                lambda _screen: "foo" in session.region_text("mode-line")
                and "foo.lisp" not in session.region_text("mode-line"),
                what="literal buffer on mode line",
            )
            session.assert_screen_text("existing candidate", match="not_contains", region="body")
            session.assert_screen_text("foo.lisp", match="not_contains", region="mode-line")
            session.quit()


@scenario("v03_p3_mx_palette", commands=["execute-extended-command", "find-file"])
def mx_palette(binary):
    with Session(binary, []) as session:
        session.wait_ready()
        session.send(keys.meta("x"))
        session.type("find")
        session.wait_for_region_contents("body", "find-file")
        session.assert_screen_text("C-x C-f", match="contains", region="screen")
        session.send(keys.ctrl("n") * 3)
        session.wait_for_region_contents("body", "4/")
        row, column = session.screen.find("find-file")
        selected = session.screen.cell_attrs(row, column + 4)
        matched = session.screen.cell_attrs(row, column)
        session.assert_external_state("selected candidate is bold", selected["bold"], True)
        session.assert_external_state(
            "matching characters use a distinct background",
            matched["bg"] != selected["bg"],
            True,
        )
        session.key("RET")
        session.wait_for_region_text("minibuffer", "Find file:")
        session.send(keys.ctrl("g"))
        session.quit()


@scenario("v03_p3_no_candidate", commands=["find-file"])
def no_candidate(binary):
    with tempfile.TemporaryDirectory(prefix="loom-p3-") as directory:
        target = os.path.join(directory, "zzq-new.txt")
        with Session(binary, []) as session:
            session.wait_ready()
            session.send(keys.ctrl("x") + keys.ctrl("f"))
            session.wait_for_region_text("minibuffer", "Find file:")
            session.type(target)
            session.key("RET")
            session.wait_for_region_text("mode-line", "zzq-new.txt")
            session.quit()


@scenario("v03_p3_buffer_annotation", commands=["switch-to-buffer"])
def buffer_annotation(binary):
    with tempfile.TemporaryDirectory(prefix="loom-p3-") as directory:
        path = os.path.join(directory, "notes.txt")
        with open(path, "w", encoding="utf-8") as source:
            source.write("original\n")
        with Session(binary, [path], columns=120) as session:
            session.wait_ready()
            session.type("changed ")
            session.wait_for_region_contents("body", "changed original")
            session.send(keys.ctrl("x") + b"b")
            session.wait_for_region_text("minibuffer", "Switch to buffer:")
            session.type("notes")
            expected_path = os.path.join(os.path.realpath(directory), "notes.txt")
            session.wait_for_text(expected_path)
            session.assert_screen_text("* " + expected_path, match="contains", region="screen")
            session.send(keys.ctrl("g"))
            session.send(keys.ctrl("_"))
            session.wait_for_region_contents("body", "original")
            session.save_buffer(path, b"original\n")
            session.quit()


@scenario("v03_p3_exact_and_history", commands=["execute-extended-command", "yank"])
def exact_and_history(binary):
    with Session(binary, []) as session:
        session.wait_ready()
        session.send(keys.meta("x"))
        session.type("yank")
        trace_count = session.command_trace_count()
        session.key("RET")
        session.wait_for_command_completion("yank", route="mx", after=trace_count)
        session.send(keys.meta("x"))
        session.send(keys.meta("p"))
        session.wait_for_region_contents("body", "M-x yank")
        session.send(keys.ctrl("g"))
        session.quit()

