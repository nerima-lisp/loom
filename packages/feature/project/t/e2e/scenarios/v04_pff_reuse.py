import os
import tempfile

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session


@scenario("v04_pff_reuse", commands=["find-file", "project-find-file", "list-buffers"])
def project_find_file_reuses_buffer(binary):
    with tempfile.TemporaryDirectory(prefix="loom-pff-") as directory:
        path = os.path.join(directory, "a.txt")
        with open(os.path.join(directory, "flake.nix"), "w") as handle:
            handle.write("{}\n")
        with open(path, "w") as handle:
            handle.write("content\n")
        with Session(binary, []) as session:
            session.wait_ready()
            session.send(keys.ctrl("x") + keys.ctrl("f"))
            session.wait_for_text("Find file: ")
            session.type(path)
            session.key("RET")
            session.wait_for_text("content")
            session.send(keys.ctrl("x") + b"pf")
            session.wait_for_text("Project file: ")
            session.type("a.txt")
            session.key("RET")
            session.wait_for_text("content")
            session.send(keys.ctrl("x") + keys.ctrl("b"))
            session.wait_for_text("*Buffer List*")
            rows = session.screen.lines()
            count = sum(path in row for row in rows)
            session.assert_external_state("buffers visiting a.txt", count, 1)
            output, code = session.quit()
            if code != 0:
                raise AssertionError(f"editor exited with {code}: {output!r}")
