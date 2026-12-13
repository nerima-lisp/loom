import json
import subprocess
import sys

from loom_e2e.commands import load_command_catalog
from loom_e2e.path_generation import generate_required_paths


def main():
    catalog = load_command_catalog(sys.argv[1])
    expected = generate_required_paths(catalog)
    assert len(expected) == 1189, len(expected)
    result = subprocess.run(
        ["nix", "develop", "-c", "sbcl", "--script", "t/path-prolog/generate.lisp"],
        input=json.dumps(catalog), text=True, stdout=subprocess.PIPE, check=True,
    )
    actual = json.loads(result.stdout)
    assert len(actual) == len(expected), (len(actual), len(expected))
    actual_by_id = {row["id"]: row for row in actual}
    expected_by_id = {row["id"]: row for row in expected}
    assert len(actual_by_id) == len(actual), "duplicate generated IDs"
    assert actual_by_id == expected_by_id, "generated path fields differ"
    print(f"matched {len(actual)} paths across all fields")


if __name__ == "__main__":
    main()
