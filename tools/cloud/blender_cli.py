"""Minimal `blender` command-line stand-in backed by the official `bpy` module.

The cloud container cannot download the Blender application bundle, so the
environment installs Blender as a Python module instead. This launcher accepts
the subset of the Blender CLI the asset pipeline uses:

    blender [--background|-b] [--factory-startup] [file.blend]
            [--python script.py | --python-expr "code"] [-- script args...]
    blender --version

Scripts see the same `sys.argv` layout as under real Blender, so
`sys.argv[sys.argv.index("--") + 1:]` keeps working. There is no GUI and no
interactive mode: everything runs in background mode.
"""

import runpy
import sys

import bpy


def main() -> int:
    argv = sys.argv[1:]
    own, script_args = (argv[: argv.index("--")], argv[argv.index("--"):]) if "--" in argv else (argv, [])
    if "--version" in own or "-v" in own:
        print(f"Blender {bpy.app.version_string} (bpy module, background only)")
        return 0

    actions = []
    index = 0
    while index < len(own):
        arg = own[index]
        if arg in ("--background", "-b", "--factory-startup", "-noaudio"):
            pass
        elif arg in ("--python", "-P", "--python-expr"):
            index += 1
            if index >= len(own):
                print(f"blender_cli: {arg} needs a value", file=sys.stderr)
                return 2
            actions.append((arg, own[index]))
        elif arg.endswith(".blend"):
            actions.append(("open", arg))
        else:
            print(f"blender_cli: unsupported argument {arg!r}", file=sys.stderr)
            return 2
        index += 1

    for kind, value in actions:
        if kind == "open":
            bpy.ops.wm.open_mainfile(filepath=value)
        elif kind == "--python-expr":
            exec(compile(value, "<python-expr>", "exec"), {"__name__": "__main__"})
        else:
            sys.argv = ["blender", "--background", "--python", value] + script_args
            runpy.run_path(value, run_name="__main__")
    return 0


if __name__ == "__main__":
    sys.exit(main())
