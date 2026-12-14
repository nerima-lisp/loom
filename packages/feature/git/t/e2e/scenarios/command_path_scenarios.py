"""Register Git status acceptance scenarios from their sidecar."""

import hashlib
import importlib.util
import json
import sys
from pathlib import Path

from loom_e2e.registry import scenario

path = Path(__file__).with_name("external_git.py")
module_name = "_loom_slice_scenario_" + hashlib.sha256(str(path.resolve()).encode("utf-8")).hexdigest()
spec = importlib.util.spec_from_file_location(module_name, path)
module = importlib.util.module_from_spec(spec)
sys.modules[module_name] = module
spec.loader.exec_module(module)
cases = json.loads(Path(__file__).with_name("command-paths.json").read_text(encoding="utf-8"))
def _runner(case):
    kind = case.get("kind")
    if kind == "failure":
        return lambda binary: module.v04_p5_failure(binary, case)
    if kind == "prompt":
        return lambda binary: module.v04_p5_prompt(binary, case)
    return getattr(module, case["name"])


for case in cases["scenarios"]:
    scenario(case["name"], commands=case["commands"])(_runner(case))
