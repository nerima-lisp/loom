import json


LANE_REGISTRY = {
    "core/command": "W3-1",
    "feature/lifecycle": "W3-2",
    "feature/user-init": "W3-2",
    "feature/files": "W3-3",
    "feature/buffers": "W3-3",
    "feature/buffer-menu": "W3-3",
    "core/buffer": "W3-4",
    "renderer": "W3-4",
    "src/presentation/": "W3-4",
    "core/minibuffer": "W3-5",
    "feature/minibuffer-ui": "W3-5",
    "feature/completion": "W3-5",
    "feature/help": "W3-5",
    "feature/ui-report": "S5-PROBE",
    "feature/search": "W3-6",
    "feature/project": "W3-6",
    "feature/mode": "W3-7a",
    "feature/syntax-highlighting": "W3-7a",
    "feature/lang-lisp": "W3-7b",
    "feature/lisp-structure": "W3-7b",
    "feature/evaluation": "W3-7b",
    "feature/lang-nix": "W3-7c",
    "feature/lang-web": "W3-7d",
    "feature/lang-markup": "W3-7e",
    "feature/kill-ring": "W3-8",
    "feature/clipboard": "W3-8",
    "feature/mouse": "W3-8",
    "feature/lsp": "W3-9",
    "feature/file-tree": "W3-10",
    "feature/window": "W3-10",
    "feature/workspace": "W3-10",
    "feature/session": "W3-10",
    "feature/bookmark": "W3-10",
    "feature/register": "W3-10",
    "feature/keyboard-macro": "W3-10",
    "feature/shell": "W3-11",
    "feature/format": "W3-11",
    "feature/git": "W3-11",
    "feature/terminal": "W3-11",
    "feature/auto-save": "W3-11",
}


def _key_entry(key):
    signature = json.dumps(key, sort_keys=True, separators=(",", ":"))
    return f"key:{signature}"

