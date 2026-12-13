"""File control characters must stay out of terminal output when rendered."""

import os
import tempfile

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session


@scenario("files/control-characters", commands=["save-buffer"])
def text_control_characters(binary):
    osc = b"\x1b]0;s1-title\x07"
    sgr = b"\x1b[31m"
    c1_csi = "\u009b2J".encode("utf-8")
    contents = b"\n".join(
        (
            b"before-OSC" + osc + b"after-OSC",
            b"before-SGR" + sgr + b"after-SGR",
            b"before-C1" + c1_csi + b"after-C1 remains visible",
        )
    ) + b"\n"

    with tempfile.TemporaryDirectory(prefix="loom-e2e-controls-") as directory:
        directory = os.path.realpath(directory)
        path = os.path.join(directory, "controls.txt")
        with open(path, "wb") as handle:
            handle.write(contents)

        with Session(binary, [path]) as session:
            session.wait_ready()
            for visible_text in (
                "before-OSC",
                "after-OSC",
                "before-SGR",
                "after-SGR",
                "before-C1",
                "after-C1 remains visible",
            ):
                session.wait_for_region_contents("body", visible_text)

            session.save_buffer(path, contents)
            session.wait_for_region_exact_text("minibuffer", f"Wrote {path}")
            session.assert_file_bytes(path, contents)

            output, code = session.quit()
            if code != 0:
                raise AssertionError(
                    f"text control character scenario exited with {code}: {output!r}"
                )

            terminal_output = session.output_bytes
            for label, sequence in (
                ("OSC", osc),
                ("SGR", sgr),
                ("C1 CSI", c1_csi),
            ):
                if session.observe_pty_output(
                    terminal_output,
                    sequence,
                    match="not_contains",
                    purpose=f"{label} control sequence stays out of terminal output",
                ) is not True:
                    raise AssertionError(
                        f"S1: raw {label} control sequence reached terminal output: "
                        f"{sequence!r}; output was {terminal_output!r}"
                    )


@scenario("v03_cc_display", commands=["move-end-of-line", "forward-char", "save-buffer"])
def v03_cc_display(binary):
    contents = b"a\x1bb\n"
    with tempfile.TemporaryDirectory(prefix="loom-e2e-cc-") as directory:
        path = os.path.join(os.path.realpath(directory), "controls.txt")
        with open(path, "wb") as handle:
            handle.write(contents)
        with Session(binary, [path]) as session:
            session.wait_ready()
            session.wait_for_region_exact_text("body", "a^[b", index=0)
            session.send(keys.ctrl("e"))
            session.wait_for_region_cursor("body", 4)
            session.send(keys.ctrl("a") + keys.ctrl("f"))
            session.wait_for_region_cursor("body", 1)
            session.send(keys.ctrl("f"))
            session.wait_for_region_cursor("body", 3)
            session.save_buffer(path, contents)
            session.assert_file_bytes(path, contents)
            output, code = session.quit()
            if code != 0:
                raise AssertionError(f"loom exited with {code}: {output!r}")


@scenario("v03_cc_text_control", commands=["save-buffer"])
def v03_cc_representations(binary):
    contents = b"\x00\x1f\x7f" + "\u0080\u009f".encode("utf-8") + b" ^[\n"
    with tempfile.TemporaryDirectory(prefix="loom-e2e-cc-") as directory:
        path = os.path.join(os.path.realpath(directory), "controls.txt")
        with open(path, "wb") as handle:
            handle.write(contents)
        with Session(binary, [path]) as session:
            session.wait_ready()
            session.wait_for_region_exact_text("body", r"^@^_^?\200\237 ^[", index=0)
            row = session.layout.row("body", 0)
            origin = session.layout.body_x
            control_fg = session.screen.cell_attrs(row, origin)["fg"]
            literal_fg = session.screen.cell_attrs(row, origin + 15)["fg"]
            session.assert_external_state("control character face", control_fg != literal_fg, True)
            for column in (1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13):
                session.assert_cell_attrs(row, origin + column, {"fg": control_fg})
            session.save_buffer(path, contents)
            session.assert_file_bytes(path, contents)
            output, code = session.quit()
            if code != 0:
                raise AssertionError(f"loom exited with {code}: {output!r}")


@scenario("v03_cc_wrap", commands=["move-end-of-line", "forward-char"])
def v03_cc_wrap(binary):
    contents = b"aaaaaaaaaa\x1bb\n"
    with tempfile.TemporaryDirectory(prefix="loom-e2e-cc-") as directory:
        path = os.path.join(os.path.realpath(directory), "controls.txt")
        with open(path, "wb") as handle:
            handle.write(contents)
        with Session(binary, [path], columns=12, rows=8) as session:
            session.wait_ready()
            session.wait_for_region_exact_text("body", "aaaaaaaaaa^[", index=0)
            session.wait_for_region_exact_text("body", "b", index=1)
            session.send(keys.ctrl("e"))
            session.wait_for_region_cursor("body", 1, index=1)
            session.send(keys.ctrl("a"))
            for _ in range(11):
                session.send(keys.ctrl("f"))
            session.wait_for_region_cursor("body", 0, index=1)
            session.assert_file_bytes(path, contents)
            output, code = session.quit()
            if code != 0:
                raise AssertionError(f"loom exited with {code}: {output!r}")


@scenario("v03_cc_horizontal_scroll", commands=["move-end-of-line"])
def v03_cc_horizontal_scroll(binary):
    contents = b"aaaaaaaaaa\x1bb\n"
    with tempfile.TemporaryDirectory(prefix="loom-e2e-cc-") as directory:
        path = os.path.join(os.path.realpath(directory), "controls.py")
        with open(path, "wb") as handle:
            handle.write(contents)
        with Session(binary, [path], columns=12, rows=8) as session:
            session.wait_ready()
            session.send(keys.ctrl("e"))
            edge = session.columns - session.layout.body_x - 1
            session.wait_for_region_cursor("body", edge)
            session.wait_for_region_text("body", "^[b", index=0)
            session.assert_file_bytes(path, contents)
            output, code = session.quit()
            if code != 0:
                raise AssertionError(f"loom exited with {code}: {output!r}")


@scenario("v03_cc_visual_move", commands=["next-line"])
def v03_cc_visual_move(binary):
    contents = b"aaaaaaaa\x1bbbbbbbbb\n"
    with tempfile.TemporaryDirectory(prefix="loom-e2e-cc-") as directory:
        path = os.path.join(os.path.realpath(directory), "controls.txt")
        with open(path, "wb") as handle:
            handle.write(contents)
        with Session(binary, [path], columns=12, rows=8) as session:
            session.wait_ready()
            session.wait_for_region_exact_text("body", "aaaaaaaa^[bb", index=0)
            session.send(keys.ctrl("n"))
            session.wait_for_region_cursor("body", 0, index=1)
            session.assert_file_bytes(path, contents)
            output, code = session.quit()
            if code != 0:
                raise AssertionError(f"loom exited with {code}: {output!r}")


@scenario("v03_cc_edit", commands=["save-buffer"])
def v03_cc_edit(binary):
    contents = b"a\x1bb\n"
    with tempfile.TemporaryDirectory(prefix="loom-e2e-cc-") as directory:
        path = os.path.join(os.path.realpath(directory), "controls.txt")
        with open(path, "wb") as handle:
            handle.write(contents)
        with Session(binary, [path]) as session:
            session.wait_ready()
            session.wait_for_region_exact_text("body", "a^[b", index=0)
            session.type("x")
            session.wait_for_region_exact_text("body", "xa^[b", index=0)
            session.save_buffer(path, b"x" + contents)
            session.assert_file_bytes(path, b"x" + contents)
            output, code = session.quit()
            if code != 0:
                raise AssertionError(f"loom exited with {code}: {output!r}")


@scenario("v03_cc_wrap_split", commands=["forward-char"])
def v03_cc_wrap_split(binary):
    contents = b"aaaaaaaaaaa\x1bb\n"
    with tempfile.TemporaryDirectory(prefix="loom-e2e-cc-") as directory:
        path = os.path.join(os.path.realpath(directory), "controls.txt")
        with open(path, "wb") as handle:
            handle.write(contents)
        with Session(binary, [path], columns=12, rows=8) as session:
            session.wait_ready()
            session.wait_for_region_exact_text("body", "aaaaaaaaaaa^", index=0)
            session.wait_for_region_exact_text("body", "[b", index=1)
            for _ in range(12):
                session.send(keys.ctrl("f"))
            session.wait_for_region_cursor("body", 1, index=1)
            session.assert_file_bytes(path, contents)
            output, code = session.quit()
            if code != 0:
                raise AssertionError(f"loom exited with {code}: {output!r}")
