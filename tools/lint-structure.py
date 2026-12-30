#!/usr/bin/env python3
"""Objective structure gate for giveandgo-engine projects. Run from a project root:

    python tools/lint-structure.py

Works in the framework checkout itself (no project.godot needed) and in any
game project that contains the framework, including the reference game.

Checks:
1. No code file (.gd, .py) is longer than 500 lines.
2. No folder holds more than 10 entries (files or sub-folders). Dotfiles,
   *.import and *.uid sidecars do not count.
3. Module boundaries: a module may only use classes and res:// paths from the
   modules listed in ALLOWED (core/ must not touch any module). Modes may also
   reference each other's scene paths for guarded navigation (NAV_PATHS), but
   never each other's classes. Test files (anything under a tests/ folder) are
   not shipped code: they may use classes and paths from any module to test
   integration across modules.

New games declare their own mode modules without touching this file. Create
`tools/framework.json` at the project root (or `tools/authoring/framework.json`
when the tools folder is at its entry cap):

    {
      "modules": {
        "delivery": ["stage", "arenas", "players", "balls", "enemies", "goals", "lobby"]
      },
      "nav_paths": {
        "lobby": ["delivery"],
        "delivery": ["lobby", "campaign"]
      }
    }

`modules` adds entries to ALLOWED (the module itself is always allowed);
`nav_paths` adds modules a module may reference through scene path strings
only. The keys of both objects are created if missing.

A nested `giveandgo-engine/` folder (the framework checkout inside a game)
is skipped everywhere. Exits with 0 when every rule holds, 1 otherwise.
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAX_LINES = 500
MAX_ENTRIES = 10
SKIP_DIRS = {"engines", ".godot", ".git", ".freebuff", "__pycache__", "_tmp_preview", "giveandgo-engine"}
CODE_EXTENSIONS = {".gd", ".py"}
COUNTED_ROOTS = ["core", "modules", "tools", "docs", "skills"]

# module -> modules it may use (plus itself). Data flows one way: core <- actors <- stage <- modes.
BASE_ALLOWED = {
    "core": set(),
    "arenas": set(),
    "balls": {"arenas"},
    "goals": set(),
    "players": {"balls", "arenas"},
    "enemies": {"balls", "arenas"},
    "stage": {"arenas", "players", "balls", "enemies", "goals"},
    "lobby": {"stage", "arenas", "players", "balls", "enemies"},
}
# The reference game's modes are kept here so this same file also lints it.
REFERENCE_ALLOWED = {
    "campaign": {"stage", "arenas", "players", "balls", "enemies", "goals", "lobby"},
    "arcade": {"stage", "arenas", "players", "balls", "enemies", "lobby"},
    "lab": {"stage", "arenas", "players", "balls", "enemies", "goals"},
}
# `arenas` sits below the actors: it owns the tile grid and tile physics that
# balls, players and enemies move on. `lobby` holds the main menu, the one
# shared login screen, versus and the shared Teamshot mode (which uses enemies); it sits above `stage` and below the
# other modes, which use its shared login classes. Mode modules may reference
# each other only through scene paths for guarded navigation (NAV_PATHS), never
# through classes, so any mode plus core/ can be packed on its own.
BASE_NAV_PATHS = {
    "lobby": {"campaign", "arcade", "lab"},
    "campaign": {"arcade", "lab", "lobby"},
    "arcade": {"campaign", "lab", "lobby"},
    "lab": {"campaign", "lobby"},
}
FRAMEWORK_CONFIGS = (os.path.join("tools", "framework.json"), os.path.join("tools", "authoring", "framework.json"))

CLASS_RE = re.compile(r"^\s*class_name\s+([A-Za-z_][A-Za-z0-9_]*)", re.MULTILINE)
MODULE_PATH_RE = re.compile(r"res://modules/([a-zA-Z0-9_-]+)/")


def is_ignored(name):
    return name.startswith(".") or name.endswith(".import") or name.endswith(".uid") or name in SKIP_DIRS


def load_config():
    """Effective ALLOWED and NAV_PATHS for this project (base + tools/framework.json)."""
    allowed = {name: set(values) for name, values in BASE_ALLOWED.items()}
    allowed.update({name: set(values) for name, values in REFERENCE_ALLOWED.items()})
    nav = {name: set(values) for name, values in BASE_NAV_PATHS.items()}
    for relative in FRAMEWORK_CONFIGS:
        path = os.path.join(ROOT, relative)
        if not os.path.isfile(path):
            continue
        try:
            with open(path, "r", encoding="utf-8") as handle:
                data = json.load(handle)
        except (OSError, ValueError) as error:
            print("FAIL Framework config:\n  - %s: %s" % (relative, error))
            sys.exit(1)
        for module, uses in (data.get("modules") or {}).items():
            if not isinstance(uses, list) or not re.match(r"^[A-Za-z_][A-Za-z0-9_-]*$", module):
                print("FAIL Framework config:\n  - %s: bad modules entry for %r" % (relative, module))
                sys.exit(1)
            allowed.setdefault(module, set()).update(str(item) for item in uses)
        for module, paths in (data.get("nav_paths") or {}).items():
            if not isinstance(paths, list):
                print("FAIL Framework config:\n  - %s: bad nav_paths entry for %r" % (relative, module))
                sys.exit(1)
            nav.setdefault(module, set()).update(str(item) for item in paths)
    return allowed, nav


def walk_files(base, extensions=None):
    for current, dirs, files in os.walk(base):
        dirs[:] = sorted(d for d in dirs if d not in SKIP_DIRS and not d.startswith("."))
        for name in sorted(files):
            if extensions is None or os.path.splitext(name)[1] in extensions:
                yield os.path.join(current, name)


def rel(path):
    return os.path.relpath(path, ROOT).replace(os.sep, "/")


def check_line_limits():
    violations = []
    for folder in COUNTED_ROOTS:
        base = os.path.join(ROOT, folder)
        if not os.path.isdir(base):
            continue
        for path in walk_files(base, CODE_EXTENSIONS):
            with open(path, "r", encoding="utf-8", errors="replace") as handle:
                lines = sum(1 for _ in handle)
            if lines > MAX_LINES:
                violations.append("%s: %d lines (limit %d)" % (rel(path), lines, MAX_LINES))
    return violations


def check_folder_entries():
    violations = []
    folders = [ROOT] + [os.path.join(ROOT, name) for name in COUNTED_ROOTS]
    for folder in folders:
        if not os.path.isdir(folder):
            continue
        for current, dirs, _files in os.walk(folder):
            dirs[:] = sorted(d for d in dirs if d not in SKIP_DIRS and not d.startswith("."))
            for name in sorted(dirs):
                folders.append(os.path.join(current, name))
    seen = set()
    for folder in folders:
        if folder in seen or not os.path.isdir(folder):
            continue
        seen.add(folder)
        entries = [n for n in os.listdir(folder) if not is_ignored(n)]
        if len(entries) > MAX_ENTRIES:
            violations.append("%s: %d entries (limit %d): %s" % (rel(folder) or ".", len(entries), MAX_ENTRIES, ", ".join(sorted(entries))))
    return violations


def strip_comments(text):
    return re.sub(r"#.*", "", text)


def strip_strings(code):
    return re.sub(r'"(?:\\.|[^"\\])*"', '""', code)


def check_boundaries(allowed_map, nav_map):
    violations = []
    class_home = {}
    module_files = []
    modules_dir = os.path.join(ROOT, "modules")
    for module in sorted(os.listdir(modules_dir)) if os.path.isdir(modules_dir) else []:
        module_path = os.path.join(modules_dir, module)
        if not os.path.isdir(module_path) or module.startswith("."):
            continue
        for path in walk_files(module_path, {".gd"}):
            module_files.append((module, path))
            with open(path, "r", encoding="utf-8", errors="replace") as handle:
                match = CLASS_RE.search(handle.read())
            if match:
                class_home[match.group(1)] = module
    core_dir = os.path.join(ROOT, "core")
    if os.path.isdir(core_dir):
        for path in walk_files(core_dir, {".gd"}):
            module_files.append(("core", path))
    for module, path in module_files:
        if module not in allowed_map:
            violations.append("modules/%s: module is not declared in ALLOWED or tools/framework.json (modules)" % module)
            continue
        if "/tests/" in rel(path):
            continue
        allowed = allowed_map[module] | {module}
        allowed_paths = allowed | nav_map.get(module, set())
        with open(path, "r", encoding="utf-8", errors="replace") as handle:
            raw = handle.read()
        code = strip_comments(raw)
        used_paths = set(MODULE_PATH_RE.findall(code))
        for other in sorted(used_paths):
            if other not in allowed_paths:
                violations.append("%s: path res://modules/%s/ is not allowed for module '%s'" % (rel(path), other, module))
        identifiers = set(re.findall(r"[A-Za-z_][A-Za-z0-9_]*", strip_strings(code)))
        for name in sorted(identifiers):
            home = class_home.get(name)
            if home is None or home == module or home in allowed:
                continue
            violations.append("%s: uses class %s from module '%s'" % (rel(path), name, home))
    return violations, class_home


def main():
    allowed_map, nav_map = load_config()
    line_violations = check_line_limits()
    folder_violations = check_folder_entries()
    boundary_violations, class_home = check_boundaries(allowed_map, nav_map)
    groups = [
        ("Line limit", line_violations),
        ("Folder entries", folder_violations),
        ("Module boundaries", boundary_violations),
    ]
    failed = False
    for title, violations in groups:
        if violations:
            failed = True
            print("FAIL %s:" % title)
            for violation in violations:
                print("  - " + violation)
        else:
            print("ok   %s" % title)
    print("info %d named classes across %d modules" % (len(class_home), len(allowed_map) - 1))
    if failed:
        print("lint: FAILED")
        return 1
    print("lint: PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main())
