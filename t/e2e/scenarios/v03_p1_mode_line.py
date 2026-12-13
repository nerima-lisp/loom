"""Priority and file-format mode line acceptance scenarios."""

import os
import tempfile
from unittest.mock import patch

from loom_e2e.registry import scenario
from loom_e2e.session import Session


@scenario("v03_p1_branch_and_width", commands=["save-buffer"])
def branch_and_width(binary):
    with tempfile.TemporaryDirectory(prefix="loom-p1-") as directory:
        git_dir = os.path.join(directory, ".git")
        os.makedirs(os.path.join(git_dir, "objects"))
        os.makedirs(os.path.join(git_dir, "refs", "heads"))
        with open(os.path.join(git_dir, "HEAD"), "w", encoding="utf-8") as head:
            head.write("ref: refs/heads/priority-branch\n")
        path = os.path.join(directory, "priority-file.txt")
        with open(path, "wb") as source:
            source.write(b"text\n")
        with Session(binary, [path], columns=80) as session:
            session.wait_ready()
            session.wait_for_region_text("mode-line", "priority-branch")
            with open(os.path.join(git_dir, "HEAD"), "w", encoding="utf-8") as head:
                head.write("ref: refs/heads/updated-branch\n")
            session.type("x")
            session.wait_for_region_text("body", "xtext")
            session.assert_screen_text("priority-branch", match="contains", region="mode-line")
            session.save_buffer(path, b"xtext\n")
            session.wait_for_region_text("mode-line", "updated-branch")
            session.resize(40, 24)
            session.wait_for_region_text("mode-line", "priority-file.txt")
            session.assert_screen_text("--", match="contains", region="mode-line")
            session.assert_screen_text("updated-branch", match="not_contains", region="mode-line")
            session.quit()


@scenario("v03_p1_file_format")
def file_format(binary):
    with tempfile.TemporaryDirectory(prefix="loom-p1-") as directory:
        for name, contents, expected in (("crlf.txt", b"text\r\n", True), ("lf.txt", b"text\n", False)):
            path = os.path.join(directory, name)
            with open(path, "wb") as source:
                source.write(contents)
            with Session(binary, [path], columns=80) as session:
                session.wait_ready()
                session.wait_for_region_text("mode-line", name)
                session.assert_screen_text("CRLF", match="contains" if expected else "not_contains", region="mode-line")
                session.assert_screen_text("UTF-8", match="not_contains", region="mode-line")
                session.assert_screen_text("  LF", match="not_contains", region="mode-line")
                session.quit()


@scenario("v03_p1_no_git")
def no_git(binary):
    with tempfile.TemporaryDirectory(prefix="loom-p1-") as directory:
        path = os.path.join(directory, "outside.txt")
        with open(path, "wb") as source:
            source.write(b"text\n")
        with Session(binary, [path], columns=80) as session:
            session.wait_ready()
            session.wait_for_region_text("mode-line", "outside.txt")
            session.assert_screen_text("Git:", match="not_contains", region="mode-line")
            session.quit()
        git_dir = os.path.join(directory, ".git")
        os.makedirs(os.path.join(git_dir, "objects"))
        os.makedirs(os.path.join(git_dir, "refs", "heads"))
        with open(os.path.join(git_dir, "HEAD"), "w", encoding="utf-8") as head:
            head.write("ref: refs/heads/priority-branch\n")
        with patch.dict(os.environ, {"PATH": directory}):
            with Session(binary, [path], columns=80) as session:
                session.wait_ready()
                session.wait_for_region_text("mode-line", "outside.txt")
                session.assert_screen_text("Git:", match="not_contains", region="mode-line")
                session.quit()
