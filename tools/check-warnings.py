#!/usr/bin/env python3
"""GDScript warning gate. Run from the game project root:

    python tools/check-warnings.py

The Godot editor debugger lists every enabled GDScript warning. The plain
command line stays quiet about them, so this tool briefly raises every
warning that is enabled in project.godot to an error, asks Godot to compile
every script (tools/dev/compile-all.gd) and prints the diagnostics. It always
restores project.godot afterwards. Exits 1 when any warning is reported.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time

ENGINE_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.abspath(os.getcwd())
GODOT = os.path.join(os.path.dirname(ROOT), "engines", "godot-v4.8.exe")
if not os.path.exists(GODOT):
    GODOT = os.path.join(ROOT, "engines", "godot-v4.8.exe")
PROJECT = os.path.join(ROOT, "project.godot")

# Every warning that is on ("warn") in a default Godot 4.8 project. These are
# the ones the editor debugger lists for this project. Run with --strict to
# also check the unsafe_* family and discarded return values (off by default).
WARNINGS = [
    "unassigned_variable", "unassigned_variable_op_assign", "unused_variable",
    "unused_local_constant", "unused_private_class_variable", "unused_parameter",
    "unused_signal", "shadowed_variable", "shadowed_variable_base_class",
    "shadowed_global_identifier", "unreachable_code", "unreachable_pattern",
    "standalone_expression", "standalone_ternary", "incompatible_ternary",
    "untyped_declaration", "unsafe_void_return", "static_called_on_instance",
    "redundant_static_unload", "redundant_await", "assert_always_true",
    "assert_always_false", "integer_division", "narrowing_conversion",
    "int_as_enum_without_cast", "int_as_enum_without_match",
    "enum_variable_without_default", "deprecated_keyword", "confusable_identifier",
    "confusable_local_declaration", "confusable_local_usage",
    "confusable_capture_reassignment", "confusable_temporary_modification",
    "inference_on_variant", "onready_with_cast", "property_used_as_function",
    "constant_used_as_function", "function_used_as_property",
]
STRICT_WARNINGS = [
    "unsafe_property_access", "unsafe_method_access", "unsafe_cast",
    "unsafe_call_argument", "return_value_discarded", "missing_await",
]


def patched_project(original, names):
    lines = original.splitlines()
    out = []
    in_debug = False
    injected = False
    for line in lines:
        if line.startswith("[") and line.endswith("]"):
            if in_debug and not injected:
                for name in names:
                    out.append("gdscript/warnings/%s=2" % name)
                injected = True
            in_debug = line == "[debug]"
            out.append(line)
            continue
        if in_debug and line.startswith("gdscript/warnings/"):
            key = line.split("=", 1)[0].split("/", 2)[-1]
            if key in names:
                continue
        out.append(line)
    if in_debug and not injected:
        for name in names:
            out.append("gdscript/warnings/%s=2" % name)
    return "\n".join(out) + "\n"


LOCK = os.path.join(ENGINE_ROOT, "tools", "dev", ".warn-lock")
COMPILE_SCRIPT = "res://giveandgo-engine/tools/dev/compile-all.gd"


def acquire_lock():
    """Only one run at a time: the check edits project.godot while it runs."""
    waited = 0.0
    while True:
        try:
            handle = os.open(LOCK, os.O_CREAT | os.O_EXCL | os.O_WRONLY)
            os.close(handle)
            return
        except FileExistsError:
            time.sleep(0.5)
            waited += 0.5
            if waited > 900.0:
                print("check-warnings: timed out waiting for %s" % LOCK)
                sys.exit(2)


def main():
    if not os.path.exists(GODOT):
        print("check-warnings: Godot binary missing at %s" % GODOT)
        return 1
    names = list(WARNINGS)
    if "--strict" in sys.argv:
        names += STRICT_WARNINGS
    # --only=core/ui,modules/stage prints and counts only those path prefixes.
    only = []
    for arg in sys.argv[1:]:
        if arg.startswith("--only="):
            only = [part.strip() for part in arg.split("=", 1)[1].split(",") if part.strip()]
    acquire_lock()
    result = None
    try:
        with open(PROJECT, "r", encoding="utf-8") as handle:
            original = handle.read()
        backup = tempfile.NamedTemporaryFile(delete=False)
        backup.close()
        shutil.copyfile(PROJECT, backup.name)
        try:
            with open(PROJECT, "w", encoding="utf-8", newline="\n") as handle:
                handle.write(patched_project(original, names))
            result = subprocess.run(
                [GODOT, "--headless", "--path", ROOT, "--script", "res://giveandgo-engine/tools/dev/compile-all.gd"],
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace",
            )
        finally:
            shutil.copyfile(backup.name, PROJECT)
            os.unlink(backup.name)
    finally:
        if os.path.exists(LOCK):
            os.unlink(LOCK)
    output = result.stdout
    found = []
    lines = output.splitlines()
    for index, line in enumerate(lines):
        if "SCRIPT ERROR" in line or "Parse Error" in line:
            location = lines[index + 1].strip() if index + 1 < len(lines) else ""
            item = "%s  %s" % (line.replace("SCRIPT ERROR: ", "").strip(), location.replace("at: GDScript::reload ", ""))
            if only and not any("(res://%s" % prefix in item for prefix in only):
                continue
            found.append(item)
    if not found:
        summary = [line for line in lines if line.startswith("compile-all:")]
        print("warnings: none (%s)" % (summary[-1] if summary else "ok"))
        return 0
    unique = sorted(set(found))
    print("warnings: %d diagnostic(s)" % len(unique))
    for item in unique:
        print("  " + item)
    return 1


if __name__ == "__main__":
    sys.exit(main())
