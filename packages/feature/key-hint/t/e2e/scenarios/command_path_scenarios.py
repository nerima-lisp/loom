"""Key hint timing acceptance scenarios."""

import json
import re
import time
from pathlib import Path

from loom_e2e import keys
from loom_e2e.registry import scenario
from loom_e2e.session import Session


def delayed(binary):
    with Session(binary, []) as session:
        session.wait_ready()
        session.send(keys.ctrl("x"))
        session.wait_until(
            lambda screen: screen.find("C-f") is not None and screen.find("find-file") is not None,
            timeout=1.5,
            what="the delayed key hint to appear",
        )
        session.assert_screen_text("C-f", match="contains", region="screen")
        session.assert_screen_text("find-file", match="contains", region="screen")
        session.send(keys.ctrl("f"))
        session.wait_for_region_text("minibuffer", "Find file: ")
        session.assert_external_state("hint removed", "find-file" not in session.screen.dump(), True)
        session.send(keys.ctrl("g"))
        session.quit()


def fast(binary):
    with Session(binary, []) as session:
        session.wait_ready()
        start = len(session.output_bytes)
        session.send(keys.ctrl("x"))
        pressed_at = time.monotonic()
        time.sleep(0.05)
        session.send(keys.ctrl("f"))
        session.assert_external_state("keys within 100ms", time.monotonic() - pressed_at < 0.1, True)
        session.wait_for_region_text("minibuffer", "Find file: ")
        deadline = time.monotonic() + 0.75
        while time.monotonic() < deadline:
            session.pump(0.02)
        emitted = session.output_bytes[start:]
        session.assert_external_state("command hint never emitted", b"find-file" not in emitted, True)
        session.assert_external_state("key hint never emitted", b"C-f" not in emitted, True)
        session.send(keys.ctrl("g"))
        session.quit()


def overflow_and_cancel(binary):
    with Session(binary, [], columns=40, rows=9) as session:
        session.wait_ready()
        upper_rows = session.screen.lines()[:5]
        session.send(keys.ctrl("x"))
        session.wait_for_text("more", timeout=1.5)
        session.assert_external_state("overflow count", bool(re.search(r"\+\d+ more", session.screen.dump())), True)
        row, _column = session.screen.find("more")
        session.assert_external_state("hint fits above echo line", 5 <= row <= 7, True)
        session.assert_external_state("rows outside hint unchanged", session.screen.lines()[:5], upper_rows)
        session.send(keys.ctrl("g"))
        session.wait_for_text_absent("more")
        session.assert_external_state("hint cancelled", "more" not in session.screen.dump(), True)
        session.quit()


_CASES = json.loads(Path(__file__).with_name("command-paths.json").read_text(encoding="utf-8"))
_RUNNERS = {"v03_p2_delayed": delayed, "v03_p2_fast": fast, "v03_p2_overflow_cancel": overflow_and_cancel}
for case in _CASES["scenarios"]:
    scenario(case["name"], commands=case["commands"])(_RUNNERS[case["name"]])
