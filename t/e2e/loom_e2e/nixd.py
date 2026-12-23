"""Launch the real nixd against a stub nixpkgs."""

import os
import shlex
import shutil
import subprocess


def _nixd_command():
    command = shutil.which("nixd")
    if command:
        return command
    store_path = subprocess.check_output(
        ["nix", "eval", "--raw", "nixpkgs#nixd"], text=True
    ).strip()
    executable = os.path.join(store_path, "bin", "nixd")
    if not os.path.isfile(executable) or not os.access(executable, os.X_OK):
        raise RuntimeError(
            "nixd package output does not contain an executable bin/nixd"
        )
    return executable


def write_nixd_launcher(directory):
    """Write a launcher that execs nixd with a stub <nixpkgs>; return its path.

    nixd evaluates <nixpkgs> in nixd-attrset-eval workers that outlive it, so the
    real nixpkgs would consume CPU during the scenarios that follow.
    """
    nixpkgs = os.path.join(directory, "stub-nixpkgs")
    modules = os.path.join(nixpkgs, "nixos", "modules")
    os.makedirs(modules, exist_ok=True)
    with open(os.path.join(nixpkgs, "default.nix"), "w", encoding="utf-8") as handle:
        handle.write("{ ... }: { lib.evalModules = _: { options = { }; }; }\n")
    with open(os.path.join(modules, "module-list.nix"), "w", encoding="utf-8") as handle:
        handle.write("[ ]\n")
    launcher = os.path.join(directory, "nixd")
    with open(launcher, "w", encoding="utf-8") as handle:
        handle.write(
            "#!/bin/sh\n"
            "NIX_PATH=" + shlex.quote("nixpkgs=" + nixpkgs) + "\n"
            "export NIX_PATH\n"
            "exec " + shlex.quote(_nixd_command()) + "\n"
        )
    os.chmod(launcher, 0o755)
    return launcher
