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
            session.wait_for_region_text("mode-line", "foo")
            session.assert_screen_text("existing candidate", match="not_contains", region="body")
            session.assert_screen_text("foo.lisp", match="not_contains", region="mode-line")
            session.quit()
