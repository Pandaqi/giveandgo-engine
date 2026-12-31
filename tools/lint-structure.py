#!/usr/bin/env python3
"""Objective structure gate for a giveandgo-engine game project. Run from the
game project root (the engine is the `giveandgo-engine/` checkout inside it):

    python giveandgo-engine/tools/lint-structure.py

Run from inside the engine checkout itself, it lints the engine alone.

Checks:
1. No code file (.gd, .py) is longer than 500 lines.
2. No folder holds more than 10 entries (files or sub-folders). Dotfiles,
   *.import and *.uid sidecars do not count.
3. Module boundaries: a module may only use classes and res:// paths from the
   modules allowed to it (the engine graph lives here, the game declares its
   own modules in tools/framework.json or tools/authoring/framework.json):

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
   only. Engine modules may never reference game modules (or the game's
   `res://modules/...` paths); tests under `tests/` are exempt.

Exits 0 when every rule holds, 1 otherwise.
"""
import json
import os
import re
import sys

ENGINE_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CWD = os.path.abspath(os.getcwd())
IN_GAME = CWD != ENGINE_ROOT and os.path.isfile(os.path.join(CWD, "project.godot"))
PROJECT_ROOT = CWD if IN_GAME else None
DISPLAY_ROOT = PROJECT_ROOT if IN_GAME else ENGINE_ROOT

MAX_LINES = 500
MAX_ENTRIES = 10
SKIP_DIRS = {"engines", ".godot", ".git", ".freebuff", "__pycache__", "_tmp_preview", "giveandgo-engine"}
CODE_EXTENSIONS = {".gd", ".py"}
ENGINE_COUNTED_ROOTS = ["core", "modules", "tools", "docs", "skills", "template"]
GAME_COUNTED_ROOTS = ["modules", "tools", "docs", "skills", "data"]

# Engine modules: module -> modules it may use (plus itself). Data flows one way:
# core <- arenas/actors <- stage <- lobby <- game modes.
ENGINE_ALLOWED = {
    "core": set(),
    "arenas": set(),
    "balls": {"arenas"},
    "goals": set(),
    "players": {"balls", "arenas"},
    "enemies": {"balls", "arenas"},
    "stage": {"arenas", "players", "balls", "enemies", "goals"},
    "lobby": {"stage", "arenas", "players", "balls", "enemies"},
    "placement": {"arenas"},
    "pathing": {"arenas"},
    "boomerang": set(),
}
ENGINE_NAV_PATHS = {}
FRAMEWORK_CONFIGS = (os.path.join("tools", "framework.json"), os.path.join("tools", "authoring", "framework.json"))

CLASS_RE = re.compile(r"^\s*class_name\s+([A-Za-z_][A-Za-z0-9_]*)", re.MULTILINE)
ENGINE_MODULE_RE = re.compile(r"res://giveandgo-engine/modules/([a-zA-Z0-9_-]+)/")
GAME_MODULE_RE = re.compile(r"res://modules/([a-zA-Z0-9_-]+)/")


def is_ignored(name):
    return name.startswith(".") or name.endswith(".import") or name.endswith(".uid") or name in SKIP_DIRS


def rel(path):
    return os.path.relpath(path, DISPLAY_ROOT).replace(os.sep, "/")


def walk_files(base, extensions=None):
    for current, dirs, files in os.walk(base):
        dirs[:] = sorted(d for d in dirs if d not in SKIP_DIRS and not d.startswith("."))
        for name in sorted(files):
            if extensions is None or os.path.splitext(name)[1] in extensions:
                yield os.path.join(current, name)


def load_game_config():
    """Game module declarations: (modules, nav_paths, errors)."""
    allowed = {}
    nav = {}
    errors = []
    if PROJECT_ROOT is None:
        return allowed, nav, errors
    for relative in FRAMEWORK_CONFIGS:
        path = os.path.join(PROJECT_ROOT, relative)
        if not os.path.isfile(path):
            continue
        try:
            with open(path, "r", encoding="utf-8") as handle:
                data = json.load(handle)
        except (OSError, ValueError) as error:
            errors.append("%s: %s" % (relative, error))
            continue
        for module, uses in (data.get("modules") or {}).items():
            if not isinstance(uses, list) or not re.match(r"^[A-Za-z_][A-Za-z0-9_-]*$", module):
                errors.append("%s: bad modules entry for %r" % (relative, module))
                continue
            allowed.setdefault(module, set()).update(str(item) for item in uses)
        for module, paths in (data.get("nav_paths") or {}).items():
            if not isinstance(paths, list):
                errors.append("%s: bad nav_paths entry for %r" % (relative, module))
                continue
            nav.setdefault(module, set()).update(str(item) for item in paths)
    return allowed, nav, errors


def check_line_limits():
    violations = []
    bases = [(ENGINE_ROOT, ENGINE_COUNTED_ROOTS)]
    if PROJECT_ROOT is not None:
        bases.append((PROJECT_ROOT, GAME_COUNTED_ROOTS))
    for base_root, roots in bases:
        for folder in roots:
            base = os.path.join(base_root, folder)
            if not os.path.isdir(base):
                continue
            for path in walk_files(base, CODE_EXTENSIONS):
                if "/tests/" in rel(path):
                    continue
                with open(path, "r", encoding="utf-8", errors="replace") as handle:
                    lines = sum(1 for _ in handle)
                if lines > MAX_LINES:
                    violations.append("%s: %d lines (limit %d)" % (rel(path), lines, MAX_LINES))
    return violations


def check_folder_entries():
    violations = []
    bases = [(ENGINE_ROOT, ENGINE_COUNTED_ROOTS)]
    if PROJECT_ROOT is not None:
        bases.append((PROJECT_ROOT, GAME_COUNTED_ROOTS))
    seen = set()
    for base_root, roots in bases:
        folders = [base_root] + [os.path.join(base_root, name) for name in roots]
        for folder in folders:
            if not os.path.isdir(folder):
                continue
            for current, dirs, _files in os.walk(folder):
                dirs[:] = sorted(d for d in dirs if d not in SKIP_DIRS and not d.startswith("."))
                for name in sorted(dirs):
                    folders.append(os.path.join(current, name))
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


def collect_modules():
    """Returns (module_files, class_home): list of (side, module, path)."""
    module_files = []
    class_home = {}
    for side, base in (("engine", os.path.join(ENGINE_ROOT, "modules")),
                       ("game", os.path.join(PROJECT_ROOT, "modules") if PROJECT_ROOT else "")):
        if not base or not os.path.isdir(base):
            continue
        for module in sorted(os.listdir(base)):
            module_path = os.path.join(base, module)
            if not os.path.isdir(module_path) or module.startswith("."):
                continue
            for path in walk_files(module_path, {".gd"}):
                module_files.append((side, module, path))
                with open(path, "r", encoding="utf-8", errors="replace") as handle:
                    match = CLASS_RE.search(handle.read())
                if match:
                    class_home[match.group(1)] = module
    for path in walk_files(os.path.join(ENGINE_ROOT, "core"), {".gd"}):
        module_files.append(("engine", "core", path))
    if PROJECT_ROOT is not None:
        game_core = os.path.join(PROJECT_ROOT, "core")
        if os.path.isdir(game_core):
            for path in walk_files(game_core, {".gd"}):
                module_files.append(("game", "core", path))
    return module_files, class_home


def check_boundaries(game_allowed, game_nav):
    violations = []
    module_files, class_home = collect_modules()
    declared_modules = set(ENGINE_ALLOWED) | set(game_allowed) | {"core"}
    for side, module, path in module_files:
        if module not in declared_modules:
            violations.append("%s: module '%s' is not declared in tools/framework.json (modules)" % (rel(path), module))
            continue
        if "/tests/" in rel(path):
            continue
        if module == "core":
            allowed = {"core"}
            nav = set()
        else:
            base_allowed = ENGINE_ALLOWED if side == "engine" else game_allowed
            base_nav = ENGINE_NAV_PATHS if side == "engine" else game_nav
            allowed = set(base_allowed.get(module, set())) | {module}
            nav = set(base_nav.get(module, set()))
        allowed_paths = allowed | nav
        with open(path, "r", encoding="utf-8", errors="replace") as handle:
            raw = handle.read()
        code = strip_comments(raw)
        if side == "engine":
            for other in sorted(set(ENGINE_MODULE_RE.findall(code))):
                if other not in allowed_paths:
                    violations.append("%s: path res://giveandgo-engine/modules/%s/ is not allowed for module '%s'" % (rel(path), other, module))
            if GAME_MODULE_RE.search(code):
                violations.append("%s: engine code may not reference game modules (res://modules/...)" % rel(path))
        else:
            for other in sorted(set(ENGINE_MODULE_RE.findall(code))):
                if other not in allowed_paths:
                    violations.append("%s: path res://giveandgo-engine/modules/%s/ is not allowed for module '%s'" % (rel(path), other, module))
            for other in sorted(set(GAME_MODULE_RE.findall(code))):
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
    game_allowed, game_nav, config_errors = load_game_config()
    if config_errors:
        print("FAIL Framework config:")
        for error in config_errors:
            print("  - " + error)
        sys.exit(1)
    line_violations = check_line_limits()
    folder_violations = check_folder_entries()
    boundary_violations, class_home = check_boundaries(game_allowed, game_nav)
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
    scope = "engine + game" if PROJECT_ROOT is not None else "engine"
    print("info %d named classes across %d modules (%s)" % (len(class_home), len(ENGINE_ALLOWED) + len(game_allowed), scope))
    if failed:
        print("lint: FAILED")
        return 1
    print("lint: PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main())
