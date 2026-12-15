"""Startup screen entry and launch conditions."""

import os
import tempfile

from loom_e2e.registry import scenario
from loom_e2e.session import Session


@scenario("v03_u4_empty_home", commands=[])
def empty_home(binary):
    with Session(binary) as session:
        session.wait_for_text("*Loom*")
        session.assert_screen_text("*Loom*", match="contains", region="screen")
        session.assert_screen_text("recoverable", match="not_contains", region="body", index=None)
        session.assert_screen_text("File:", match="not_contains", region="body", index=None)
        session.assert_screen_text("Project:", match="not_contains", region="body", index=None)
        session.assert_screen_text("Previous session", match="not_contains", region="body", index=None)
        session.type("x")
        session.wait_for_region_text("minibuffer", "read-only")
        session.switch_to_scratch()
        session.assert_screen_text("*scratch*", match="contains", region="mode-line")
        session.type("scratch remains editable")
        session.wait_for_region_text("body", "scratch remains editable")


@scenario("v03_u4_arguments", commands=[])
def arguments(binary):
    with tempfile.TemporaryDirectory(prefix="loom-u4-") as directory:
        path = os.path.join(directory, "file.txt")
        with open(path, "w") as stream:
            stream.write("FIRST\nSECOND\nTHIRD\n")
        for arguments in ([path], ["+3", path]):
            with Session(binary, arguments=arguments) as session:
                session.wait_for_region_text("body", "FIRST")
                session.assert_screen_text("*Loom*", match="not_contains", region="screen")


@scenario("v03_u4_manual_session", commands=["startup-screen"])
def manual_session(binary):
    with tempfile.TemporaryDirectory(prefix="loom-u4-") as directory:
        path = os.path.join(directory, "file.txt")
        with open(path, "w") as stream:
            stream.write("SESSION-FILE\n")
        with Session(binary, arguments=[path]) as session:
            session.wait_for_region_text("body", "SESSION-FILE")
            session.extended_command("startup-screen")
            session.wait_for_text("*Loom*")
            session.assert_screen_text("Previous session", match="not_contains", region="body", index=None)


@scenario("v03_u4_invalid_session", commands=["startup-screen"])
def invalid_session(binary):
    with Session(binary) as session:
        session.wait_ready()
        session.quit()
        saved = os.path.join(session.home_dir, ".loom", "session", "last.sexp")
        with open(saved, "w") as stream:
            stream.write("(")
        session.restart()
        session.wait_for_text("*Loom*")
        session.assert_screen_text("Previous session", match="contains", region="body", index=None)
        session.extended_command("startup-screen")
        session.assert_screen_text("Previous session", match="contains", region="body", index=None)
        session.send(b"\x1b<" + b"\x0e")
        session.key("RET")
        session.wait_for_region_text("minibuffer", "Cannot restore session:")


def _session_fixture(session, files, recent):
    import json

    saved = os.path.join(session.home_dir, ".loom", "session", "last.sexp")
    quote = lambda value: json.dumps(value, ensure_ascii=True)
    file_rows = " ".join(f"({quote(path)} 0 0 nil nil)" for path in files)
    recent_rows = " ".join(quote(path) for path in recent)
    layout = "(:leaf 0 0)" if files else "(:leaf :scratch 0)"
    with open(saved, "w") as stream:
        stream.write(f'( :loom-auto-session-1 ({file_rows}) (("main" {layout} 0)) 0 ({recent_rows}) nil nil)')


@scenario("v03_u4_restore_and_manual", commands=["startup-screen"])
def restore_and_manual(binary):
    with tempfile.TemporaryDirectory(prefix="loom-u4-") as directory:
        path = os.path.join(directory, "active.txt")
        with open(path, "w") as stream:
            stream.write("RESTORED-FILE\n")
        with Session(binary) as session:
            session.wait_for_text("*Loom*")
            session.quit()
            _session_fixture(session, [path], [path])
            session.restart()
            session.wait_for_region_text("body", "RESTORED-FILE")
            session.assert_screen_text("*Loom*", match="not_contains", region="screen")
            session.extended_command("startup-screen")
            session.wait_for_region_contents("body", "Previous session")
            session.assert_screen_text("Previous session", match="contains", region="body", index=None)


@scenario("v03_u4_empty_session", commands=[])
def empty_session(binary):
    with Session(binary) as session:
        session.wait_for_text("*Loom*")
        session.quit()
        _session_fixture(session, [], [])
        session.restart()
        session.wait_for_text("*scratch*")
        session.assert_screen_text("*Loom*", match="not_contains", region="screen")


@scenario("v03_u4_recovery", commands=["startup-screen-visit", "list-recoverable-files"])
def recovery(binary):
    with Session(binary) as session:
        session.wait_for_text("*Loom*")
        recovery_dir = os.path.join(session.home_dir, ".loom", "recovery")
        os.makedirs(recovery_dir, exist_ok=True)
        with open(os.path.join(recovery_dir, "lost.txt"), "w") as stream:
            stream.write("LOST DRAFT\n")
        session.extended_command("startup-screen")
        session.wait_for_region_contents("body", "1 recoverable file(s)")
        session.send(b"\x1b<" + b"\x0e")
        session.key("RET")
        session.wait_for_text("*Loom-Recover*")
        session.assert_screen_text("lost.txt", match="contains", region="screen")


@scenario("v03_u4_visit_mx", commands=["startup-screen-visit"])
def visit_mx(binary):
    with Session(binary) as session:
        session.wait_for_text("*Loom*")
        recovery_dir = os.path.join(session.home_dir, ".loom", "recovery")
        os.makedirs(recovery_dir, exist_ok=True)
        with open(os.path.join(recovery_dir, "lost.txt"), "w") as stream:
            stream.write("LOST DRAFT\n")
        session.extended_command("startup-screen")
        session.wait_for_region_contents("body", "1 recoverable file(s)")
        session.send(b"\x1b<" + b"\x0e")
        session.extended_command("startup-screen-visit")
        session.wait_for_text("*Loom-Recover*")
        session.assert_screen_text("lost.txt", match="contains", region="screen")


@scenario("v03_u4_recent_projects", commands=["startup-screen", "startup-screen-visit"])
def recent_projects(binary):
    with tempfile.TemporaryDirectory(prefix="loom-u4-") as directory:
        recent = []
        for index in range(7):
            root = os.path.join(directory, f"p{index}")
            os.makedirs(os.path.join(root, ".git"))
            for serial in range(2):
                path = os.path.join(root, f"f{index}_{serial}.txt")
                with open(path, "w") as stream:
                    stream.write("FILE\n")
                recent.append(path)
        recent = [recent[i] for i in (0, 1, 2, 3, 4, 6, 8, 10, 12)] + [os.path.join(directory, "orphan.txt")] + [recent[i] for i in (5, 7, 9, 11, 13)]
        with open(os.path.join(directory, "p1", "project-choice.txt"), "w") as stream:
            stream.write("PROJECT-ONE-CHOICE\n")
        with Session(binary) as session:
            session.wait_for_text("*Loom*")
            session.quit()
            _session_fixture(session, [recent[0]], recent)
            session.restart()
            session.wait_for_region_text("body", "FILE")
            session.extended_command("startup-screen")
            session.wait_for_region_contents("body", f"Project: {os.path.join(directory, 'p4')}/")
            body = session.region_contents("body")
            session.assert_external_state("recent file limit", body.count("File: "), 10)
            session.assert_external_state("project limit", body.count("Project: "), 5)
            project_rows = [line for line in body.splitlines() if "Project: " in line]
            for index in range(5):
                session.assert_external_state(f"project {index} occurs once", sum(f"/p{index}/" in line for line in project_rows), 1)
            session.assert_screen_text("f2_1.txt", match="not_contains", region="body", index=None)
            session.assert_external_state("sixth project omitted", sum("/p5/" in line for line in project_rows), 0)
            session.send(b"\x1b<" + b"\x0e" * 12)
            session.key("RET")
            session.wait_for_region_text("minibuffer", "Project file:")
            session.type("project-choice.txt")
            session.key("RET")
            session.wait_for_region_text("body", "PROJECT-ONE-CHOICE")
            session.assert_screen_text("PROJECT-ONE-CHOICE", match="contains", region="body")


@scenario("v03_u4_visit_recent_file", commands=["startup-screen", "startup-screen-visit"])
def visit_recent_file(binary):
    with tempfile.TemporaryDirectory(prefix="loom-u4-recent-") as directory:
        active = os.path.join(directory, "active.txt")
        target = os.path.join(directory, "target.txt")
        for path, contents in ((active, "ACTIVE-FILE\n"), (target, "RECENT-FILE-OPENED\n")):
            with open(path, "w") as stream:
                stream.write(contents)
        with Session(binary) as session:
            session.wait_for_text("*Loom*")
            session.quit()
            _session_fixture(session, [active], [target])
            session.restart()
            session.wait_for_region_text("body", "ACTIVE-FILE")
            session.extended_command("startup-screen")
            session.wait_for_region_contents("body", "File:")
            session.send(b"\x1b<" + b"\x0e")
            session.key("RET")
            session.wait_for_region_text("body", "RECENT-FILE-OPENED")
            session.assert_screen_text("RECENT-FILE-OPENED", match="contains", region="body")


@scenario("v03_u4_unreadable_recovery", commands=[])
def unreadable_recovery(binary):
    with Session(binary) as session:
        session.wait_for_text("*Loom*")
        session.quit()
        os.unlink(os.path.join(session.home_dir, ".loom", "session", "last.sexp"))
        recovery_dir = os.path.join(session.home_dir, ".loom", "recovery")
        os.makedirs(recovery_dir, exist_ok=True)
        os.chmod(recovery_dir, 0)
        try:
            session.restart()
            session.wait_for_text("*Loom*")
            session.assert_screen_text("recoverable", match="not_contains", region="body", index=None)
        finally:
            os.chmod(recovery_dir, 0o700)


@scenario("v03_u4_restore_scratch", commands=["startup-screen", "startup-screen-visit"])
def restore_scratch(binary):
    import json

    with tempfile.TemporaryDirectory(prefix="loom-u4-restore-") as directory:
        path = os.path.join(directory, "active.txt")
        with open(path, "w") as stream:
            stream.write("RESTORED-FILE\n")
        with Session(binary) as session:
            session.wait_for_text("*Loom*")
            session.quit()
            saved = os.path.join(session.home_dir, ".loom", "session", "last.sexp")
            with open(saved, "w") as stream:
                stream.write(f'( :loom-auto-session-1 (({json.dumps(path)} 0 0 nil nil)) (("main" (:split :vertical (:leaf 0 0) (:leaf :scratch 0)) 0)) 0 nil nil nil)')
            session.restart()
            session.wait_for_region_text("body", "RESTORED-FILE")
            session.extended_command("startup-screen")
            session.wait_for_region_contents("body", "Previous session")
            session.send(b"\x1b<" + b"\x0e")
            session.key("RET")
            session.wait_for_region_contents("body", "RESTORED-FILE")
            session.assert_screen_text("RESTORED-FILE", match="contains", region="screen")
            session.assert_external_state("one scratch window", session.screen.dump().count("*scratch*"), 1)
            session.assert_screen_text("*Loom*", match="not_contains", region="screen")
