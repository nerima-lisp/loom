import re
import sys

SUMMARY = re.compile(
    r"^(\d+) passed, (\d+) skipped, (\d+) todo, (\d+) failed, (\d+) errored, \d+ total$"
)


def problem(log):
    matches = [match for line in log.splitlines() if (match := SUMMARY.match(line))]
    if not matches:
        return "no test summary in the log"
    passed, skipped, todo, failed, errored = map(int, matches[-1].groups())
    if passed == 0 or skipped or todo or failed or errored:
        return f"unacceptable test summary: {matches[-1].group(0)}"
    return None


def main(argv):
    if len(argv) != 2:
        print("usage: check-test-summary.py LOG", file=sys.stderr)
        return 2
    with open(argv[1], encoding="utf-8", errors="replace") as stream:
        message = problem(stream.read())
    if message:
        print(f"::error::{message}")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
