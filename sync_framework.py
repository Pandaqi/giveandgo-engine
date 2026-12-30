#!/usr/bin/env python3
"""Keep the giveandgo-engine framework repo and the Give & Go games in sync.

Layout (workspace root):

    giveandgo-engine/   this repo: the one shared framework
    kickback/           a game project (contains a synced COPY of the shared files)
    foodball/           another game project (same)

No game contains a nested clone of this repo. Every game keeps a synced copy
of the shared files at its own root. The list of shared files lives in
`framework-files.json` next to this script.

Commands:

    push    [--game DIR]  copy a game's shared files INTO the framework repo
                          (mirror: new files copied, changed files updated,
                          deleted files removed; framework-only files kept)
    pull    [target]      copy the framework files INTO a game project.
                          Default target: --game, else the current folder when
                          it is a game (has project.godot + modules/).
                          --force overwrites existing files, --project drops
                          template/project.godot in place when there is none.
    status  [--game DIR]  report differences between a game and the framework
                          (exit code 1 when out of sync)

Examples (from the workspace root):
    python giveandgo-engine/sync_framework.py status --game kickback
    python giveandgo-engine/sync_framework.py push --game kickback
    python giveandgo-engine/sync_framework.py pull foodball --project

Inside a game, `python tools/sync-framework.py push|status|pull` finds this
script in the sibling `../giveandgo-engine` folder and passes the game root.
"""
import argparse
import json
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MANIFEST_PATH = os.path.join(HERE, "framework-files.json")


def load_manifest():
    with open(MANIFEST_PATH, "r", encoding="utf-8") as handle:
        return json.load(handle)


def is_ignored(name, manifest):
    if name in manifest.get("ignore_names", []):
        return True
    return any(name.endswith(suffix) for suffix in manifest.get("ignore_suffixes", []))


def collect_files(root, entry, manifest):
    """Relative posix paths for one manifest entry (a file or a folder)."""
    full = os.path.join(root, entry)
    found = []
    if os.path.isfile(full):
        found.append(entry.replace(os.sep, "/"))
        if manifest.get("uid_companions", True) and entry.endswith(".gd") and os.path.isfile(full + ".uid"):
            found.append((entry + ".uid").replace(os.sep, "/"))
    elif os.path.isdir(full):
        for current, dirs, files in os.walk(full):
            dirs[:] = sorted(d for d in dirs if not is_ignored(d, manifest))
            for name in sorted(files):
                if is_ignored(name, manifest):
                    continue
                rel = os.path.relpath(os.path.join(current, name), root)
                found.append(rel.replace(os.sep, "/"))
    return found


def collect_manifest(root, entries, manifest):
    result = set()
    for entry in entries:
        result.update(collect_files(root, entry, manifest))
    return result


def same_file(a, b):
    if not os.path.isfile(b):
        return False
    if os.path.getsize(a) != os.path.getsize(b):
        return False
    with open(a, "rb") as fa, open(b, "rb") as fb:
        return fa.read() == fb.read()


def copy_file(source_root, target_root, rel):
    src = os.path.join(source_root, rel)
    dst = os.path.join(target_root, rel)
    os.makedirs(os.path.dirname(dst) or target_root, exist_ok=True)
    shutil.copyfile(src, dst)


def looks_like_game(folder):
    return os.path.isfile(os.path.join(folder, "project.godot")) and os.path.isdir(os.path.join(folder, "modules"))


def sibling_games():
    workspace = os.path.dirname(HERE)
    games = []
    try:
        names = sorted(os.listdir(workspace))
    except OSError:
        return games
    for name in names:
        folder = os.path.join(workspace, name)
        if os.path.abspath(folder) != HERE and looks_like_game(folder):
            games.append(folder)
    return games


def resolve_game(args):
    """The game folder for push/status/pull: --game, the cwd, or the only sibling game."""
    if getattr(args, "game", None):
        return os.path.abspath(args.game)
    if looks_like_game(os.getcwd()):
        return os.getcwd()
    games = sibling_games()
    if len(games) == 1:
        return games[0]
    names = ", ".join(os.path.basename(g) for g in games) or "none found"
    print("sync: cannot choose a game folder; pass --game <folder> (sibling games: %s)" % names)
    return None


def cmd_push(game_root, manifest):
    if not os.path.isdir(os.path.join(game_root, "modules")):
        print("sync: %s does not look like a game project (no modules/ folder)" % game_root)
        return 2
    copied = 0
    updated = 0
    unchanged = 0
    removed = 0
    for entry in manifest["shared"]:
        game_files = set(collect_files(game_root, entry, manifest))
        framework_files = set(collect_files(HERE, entry, manifest))
        for rel in sorted(game_files):
            target = os.path.join(HERE, rel)
            if same_file(os.path.join(game_root, rel), target):
                unchanged += 1
                continue
            existed = os.path.isfile(target)
            copy_file(game_root, HERE, rel)
            print("  %s  %s" % ("update" if existed else "push  ", rel))
            if existed:
                updated += 1
            else:
                copied += 1
        for rel in sorted(framework_files - game_files):
            os.remove(os.path.join(HERE, rel))
            print("  drop    %s" % rel)
            removed += 1
    print("push complete (%s): %d new, %d updated, %d removed, %d unchanged"
          % (os.path.basename(game_root), copied, updated, removed, unchanged))
    print("next: review with 'git -C giveandgo-engine status', commit and push the framework repo")
    return 0


def cmd_status(game_root, manifest):
    if not os.path.isdir(os.path.join(game_root, "modules")):
        print("sync: %s does not look like a game project (no modules/ folder)" % game_root)
        return 2
    missing_in_framework = []
    differs = []
    missing_in_game = []
    for entry in manifest["shared"]:
        game_files = set(collect_files(game_root, entry, manifest))
        framework_files = set(collect_files(HERE, entry, manifest))
        for rel in sorted(game_files - framework_files):
            missing_in_framework.append(rel)
        for rel in sorted(framework_files - game_files):
            missing_in_game.append(rel)
        for rel in sorted(game_files & framework_files):
            if not same_file(os.path.join(game_root, rel), os.path.join(HERE, rel)):
                differs.append(rel)
    for title, items in [
        ("missing in framework (game has it, run push)", missing_in_framework),
        ("differs (run push to update the framework)", differs),
        ("only in framework (game does not have it, run pull)", missing_in_game),
    ]:
        if items:
            print("%s: %d" % (title, len(items)))
            for rel in items:
                print("  - %s" % rel)
    if not (missing_in_framework or differs or missing_in_game):
        print("in sync (%s): the game and the framework are identical for every shared path"
              % os.path.basename(game_root))
        return 0
    return 1


def cmd_pull(target, manifest, force):
    source_root = HERE
    files = set(collect_manifest(source_root, manifest["shared"], manifest))
    files.update(collect_manifest(source_root, manifest.get("pull_extras", []), manifest))
    copied = 0
    identical = 0
    skipped = []
    for rel in sorted(files):
        src = os.path.join(source_root, rel)
        dst = os.path.join(target, rel)
        if not os.path.isfile(src):
            continue
        if os.path.isfile(dst):
            if same_file(src, dst):
                identical += 1
                continue
            if not force:
                skipped.append(rel)
                continue
        copy_file(source_root, target, rel)
        print("  pull  %s" % rel)
        copied += 1
    print("pull complete (%s): %d copied, %d already identical, %d skipped (exist, use --force to overwrite)"
          % (os.path.basename(os.path.abspath(target)), copied, identical, len(skipped)))
    for rel in skipped:
        print("  skip  %s" % rel)
    return 0


def main(argv=None):
    parser = argparse.ArgumentParser(description="Sync the giveandgo-engine framework with a Give & Go game project.")
    parser.add_argument("command", choices=["push", "pull", "status"])
    parser.add_argument("target", nargs="?", default=None, help="pull: game project folder (default: --game or the current game folder)")
    parser.add_argument("--force", action="store_true", help="pull: overwrite files that already exist")
    parser.add_argument("--project", action="store_true", help="pull: copy template/project.godot when the target has none")
    parser.add_argument("--game", default=None, help="game project folder (default: the current game folder or the only sibling game)")
    args = parser.parse_args(argv)
    manifest = load_manifest()
    if args.command in ("push", "status"):
        game_root = resolve_game(args)
        if game_root is None:
            return 2
        if args.command == "push":
            return cmd_push(game_root, manifest)
        return cmd_status(game_root, manifest)
    if args.target:
        target = os.path.abspath(args.target)
    else:
        target = resolve_game(args)
        if target is None:
            return 2
    os.makedirs(target, exist_ok=True)
    code = cmd_pull(target, manifest, args.force)
    if args.project:
        project_file = os.path.join(target, "project.godot")
        template = os.path.join(HERE, manifest["template_project"])
        if os.path.isfile(project_file):
            print("project.godot already exists in %s (kept)" % target)
        elif os.path.isfile(template):
            shutil.copyfile(template, project_file)
            print("  pull  project.godot (from template)")
    return code


if __name__ == "__main__":
    sys.exit(main())
