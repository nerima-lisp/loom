import json
from pathlib import Path
import subprocess


_SCRIPT = Path(__file__).resolve().parents[3] / "t/path-prolog/generate.lisp"


def generate_required_paths(catalog):
    result = subprocess.run(
        ["sbcl", "--script", str(_SCRIPT)],
        input=json.dumps(catalog),
        stdout=subprocess.PIPE,
        text=True,
        check=True,
    )
    return json.loads(result.stdout)
