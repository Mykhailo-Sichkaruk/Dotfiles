#!/usr/bin/env python3
"""Local commit checks and immutable, build-verified weekly releases."""

import argparse
import ast
from contextlib import contextmanager
from datetime import datetime
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import tempfile


VERSION = re.compile(r"v(\d{4})-W(\d{2})\.([1-9]\d*)\Z")
ZERO = "0" * 40
KEEP_RELEASES = 2
NIX_FLAGS = [
    "--no-update-lock-file", "--no-write-lock-file", "--abort-on-warn",
    "--show-trace", "--option", "eval-cache", "false",
    "--option", "lint-url-literals", "fatal",
    "--option", "lint-short-path-literals", "fatal",
]


def run(*args, cwd=None, capture=False, **kwargs):
    kwargs.setdefault("stdout", subprocess.PIPE if capture else None)
    return subprocess.run(
        [str(arg) for arg in args], cwd=cwd, check=True, text=True,
        **kwargs,
    ).stdout


def git(*args, cwd=None):
    return run("git", *args, cwd=cwd, capture=True).strip()


def atomic_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as output:
        output.write(json.dumps(value, indent=2) + "\n")
        temporary = output.name
    os.replace(temporary, path)


class Workflow:
    def __init__(self, tools=None):
        self.root = Path(git("rev-parse", "--show-toplevel"))
        self.common = Path(git("rev-parse", "--path-format=absolute", "--git-common-dir"))
        # Git exports these in hooks; do not let them redirect child checkouts.
        for key in ["GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_PREFIX", "GIT_COMMON_DIR"]:
            os.environ.pop(key, None)
        self.state = self.common / "dotfiles"
        self.tools = Path(tools) if tools else self.state / "tools"
        if self.tools.exists():
            os.environ["PATH"] = str(self.tools / "bin") + os.pathsep + os.environ["PATH"]
        self.policy = json.loads((self.root / "security/history-baseline.json").read_text())

    def install(self):
        if not self.tools.exists():
            raise RuntimeError("Run ./install-hooks to build the pinned local tools.")
        self.state.mkdir(exist_ok=True)
        destination = self.state / "tools"
        if not destination.exists() or self.tools.resolve() != destination.resolve():
            run("nix-store", "--add-root", destination, "--indirect", "--realise", self.tools.resolve())
        self.tools = destination
        config = self.tools / "share/dotfiles/hooks.yaml"
        run(self.tools / "bin/pre-commit", "install", "--config", config, "--hook-type", "pre-commit", cwd=self.root)
        hooks = Path(git("rev-parse", "--path-format=absolute", "--git-path", "hooks"))
        # pre-commit installs a relative config path. The hooks directory is
        # shared by linked worktrees, so keep this path absolute and rooted.
        commit_hook = hooks / "pre-commit"
        arguments = shlex.join(["hook-impl", f"--config={config}", "--hook-type=pre-commit"])
        commit_hook.write_text(re.sub(r"^ARGS=.*$", f"ARGS=({arguments})",
                                      commit_hook.read_text(), flags=re.MULTILINE))
        for name, mode in [("pre-push", "push"), ("reference-transaction", "reference")]:
            target = hooks / name
            marker = "# dotfiles-local-release-hook"
            if target.exists() and marker not in target.read_text():
                raise RuntimeError(f"Refusing to replace an unrelated hook: {target}")
            target.write_text(
                "#!/usr/bin/env bash\n" + marker + "\nset -euo pipefail\n"
                f'exec "{self.tools}/bin/python3" "{self.tools}/share/dotfiles/workflow.py" {mode} "$@"\n'
            )
            target.chmod(0o755)
        print("Installed local pre-commit, pre-push, and release-tag guards.")

    def syntax(self, paths):
        for name in paths:
            path = Path(name)
            if path.suffix == ".py":
                ast.parse(path.read_text(), filename=name)
            elif path.suffix == ".nix":
                run("nix-instantiate", "--parse", "--option", "lint-url-literals", "fatal",
                    "--option", "lint-short-path-literals", "fatal", path,
                    stdout=subprocess.DEVNULL)

    def statix(self, paths):
        for path in paths:
            run("statix", "check", path)

    def fast(self, root=None):
        root = root or self.root
        run(self.tools / "bin/pre-commit", "run", "--all-files", "--config",
            self.tools / "share/dotfiles/hooks.yaml", cwd=root)
        self.scan_tree(root)

    def scan_tree(self, root):
        # Copy regular tracked files only. Runtime secrets, sockets and browser
        # databases outside Git are not part of the configuration being released.
        with tempfile.TemporaryDirectory(prefix="dotfiles-secrets-") as directory:
            destination = Path(directory)
            files = run("git", "ls-files", "-z", cwd=root, capture=True).split("\0")
            for name in filter(None, files):
                source = root / name
                if source.is_file() and not source.is_symlink():
                    target = destination / name
                    target.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(source, target)
            run("gitleaks", "dir", destination, "--config", root / ".gitleaks.toml",
                "--redact", "--no-banner", "--verbose")

    def scan_history(self, commit, audit=False):
        boundary = self.policy["history_boundary"]
        git("rev-parse", "--verify", boundary + "^{commit}")
        options = "--all" if audit else f"{commit} ^{boundary}"
        run("gitleaks", "git", self.root, "--config", self.root / ".gitleaks.toml",
            "--redact", "--no-banner", "--verbose", "--log-opts", options)

    def evaluate(self, root):
        run("nix", "flake", "check", "--no-build", *NIX_FLAGS, cwd=root)
        result = json.loads(run("nix", "eval", "--json", *NIX_FLAGS,
                                ".#lib.validation", cwd=root, capture=True))
        print("Strict system and portable Home Manager evaluation passed.")
        return result

    def check(self, root=None):
        root = root or self.root
        self.fast(root)
        return self.evaluate(root)

    @contextmanager
    def checkout(self, commit):
        with tempfile.TemporaryDirectory(prefix="dotfiles-candidate-") as directory:
            path = Path(directory) / "source"
            run("git", "worktree", "add", "--detach", path, commit, cwd=self.root)
            try:
                yield path
            finally:
                # Only the temporary checkout created by this command is removed.
                run("git", "worktree", "remove", "--force", path, cwd=self.root)

    def verify(self, ref, build=False):
        commit = git("rev-parse", "--verify", ref + "^{commit}")
        self.scan_history(commit)
        with self.checkout(commit) as source:
            derivations = self.check(source)
            record = {"commit": commit, "checked_at": datetime.now().astimezone().isoformat(),
                      "evaluated": True, "built": False}
            if build:
                flags = ["--no-link", "--json", *NIX_FLAGS]
                outputs = json.loads(run("nix", "build", *flags,
                    ".#nixosConfigurations.MS_NixLaptop.config.system.build.toplevel",
                    ".#homeConfigurations.portable.activationPackage", cwd=source, capture=True))
                paths = {item["drvPath"]: item["outputs"]["out"] for item in outputs}
                record.update(built=True, system=paths[derivations["system"]],
                              portable=paths[derivations["portable"]])
            atomic_json(self.state / "proofs" / f"{commit}.json", record)
            return record

    def version(self):
        year, week, _ = datetime.now().isocalendar()
        prefix = f"v{year}-W{week:02d}."
        tags = git("tag", "--list", prefix + "*").splitlines()
        counters = [int(match[3]) for tag in tags if (match := VERSION.fullmatch(tag))]
        return prefix + str(max(counters, default=0) + 1)

    def record_path(self, tag):
        match = VERSION.fullmatch(tag)
        if not match:
            raise RuntimeError("Release tags must look like v2026-W47.1.")
        datetime.fromisocalendar(int(match[1]), int(match[2]), 1)
        return self.state / "releases" / tag / "release.json"

    def validate_tag(self, tag, oid=None):
        record = json.loads(self.record_path(tag).read_text())
        oid = oid or git("rev-parse", "refs/tags/" + tag)
        if git("cat-file", "-t", oid) != "tag":
            raise RuntimeError("A release must be a signed annotated tag.")
        run("git", "verify-tag", oid, cwd=self.root)
        commit = git("rev-parse", oid + "^{commit}")
        if record["commit"] != commit or not record.get("built") or not record.get("evaluated"):
            raise RuntimeError(f"Release {tag} has no successful build proof for {commit}.")

    def create(self, notes, tag=None):
        if git("status", "--porcelain", "--untracked-files=normal"):
            raise RuntimeError("Commit the complete candidate before creating a release.")
        tag = tag or self.version()
        path = self.record_path(tag)
        if path.exists() or git("tag", "--list", tag):
            raise RuntimeError(f"Release {tag} already exists; use a new version.")
        notes = Path(notes).read_text().strip()
        if not notes:
            raise RuntimeError("Release notes must describe the upstream review and changes.")
        record = self.verify("HEAD", build=True)
        record.update(tag=tag, switched=False, boot_verified=False)
        path.parent.mkdir(parents=True, exist_ok=True)
        # These are separate registered GC roots; tags themselves retain no paths.
        for kind in ["system", "portable"]:
            run("nix-store", "--add-root", path.parent / kind, "--indirect", "--realise", record[kind])
        atomic_json(path, record)
        annotation = (f"{tag}\n\n{notes}\n\nCommit: {record['commit']}\n"
                      f"System: {record['system']}\nPortable: {record['portable']}\n"
                      "Validation: static checks, strict evaluation, full builds\n"
                      "Deployment: recorded separately; no automatic switch or reboot\n")
        with tempfile.NamedTemporaryFile(mode="w") as body:
            body.write(annotation)
            body.flush()
            run("git", "tag", "-s", tag, record["commit"], "--file", body.name, cwd=self.root)
        self.prune_roots()
        print(f"Created local release {tag}; nothing was pushed or activated.")

    def deployment(self, tag, state):
        path = self.record_path(tag)
        record = json.loads(path.read_text())
        marker = "/run/booted-system" if state == "boot-verified" else "/run/current-system"
        if str(Path(marker).resolve()) != record["system"]:
            raise RuntimeError(f"{marker} does not match release {tag}.")
        record["switched"] = True
        record["switched_at"] = datetime.now().astimezone().isoformat()
        if state == "boot-verified":
            record["boot_verified"] = True
            record["boot_verified_at"] = record["switched_at"]
        atomic_json(path, record)
        self.prune_roots()

    def prune_roots(self):
        records = sorted((self.state / "releases").glob("*/release.json"),
                         key=lambda path: json.loads(path.read_text())["checked_at"], reverse=True)
        keep = set(records[:KEEP_RELEASES])
        booted = [path for path in records if json.loads(path.read_text()).get("boot_verified")]
        if booted:
            keep.add(max(booted, key=lambda path: json.loads(path.read_text())["boot_verified_at"]))
        active = {str(Path(name).resolve()) for name in ["/run/current-system", "/run/booted-system"]}
        for path in records:
            if json.loads(path.read_text())["system"] in active:
                keep.add(path)
            if path not in keep:
                for kind in ["system", "portable"]:
                    (path.parent / kind).unlink(missing_ok=True)

    def push(self, lines):
        checked = set()
        for line in lines:
            local_ref, local_oid, remote_ref, remote_oid = line.split()
            release = remote_ref.startswith("refs/tags/v")
            if release and remote_oid != ZERO and local_oid != remote_oid:
                raise RuntimeError("Published release tags cannot be replaced or deleted.")
            if local_oid == ZERO:
                continue
            if release:
                self.validate_tag(remote_ref.removeprefix("refs/tags/"), local_oid)
            commit = git("rev-parse", local_oid + "^{commit}")
            if commit not in checked:
                self.verify(commit)
                checked.add(commit)

    def references(self, lines):
        for line in lines:
            old, new, ref = line.split()
            if not ref.startswith("refs/tags/v"):
                continue
            if old != ZERO and old != new:
                raise RuntimeError("Release tags are immutable; create the next version.")
            if old == ZERO:
                self.validate_tag(ref.removeprefix("refs/tags/"), new)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    install = commands.add_parser("install")
    install.add_argument("--tools")
    syntax = commands.add_parser("syntax")
    syntax.add_argument("paths", nargs="*")
    statix = commands.add_parser("statix")
    statix.add_argument("paths", nargs="*")
    check = commands.add_parser("check")
    check.add_argument("--fast", action="store_true")
    check.add_argument("--history", action="store_true")
    check.add_argument("--audit-history", action="store_true")
    verify = commands.add_parser("verify")
    verify.add_argument("ref", nargs="?", default="HEAD")
    verify.add_argument("--build", action="store_true")
    create = commands.add_parser("create")
    create.add_argument("--notes", required=True)
    create.add_argument("--version")
    commands.add_parser("next-version")
    commands.add_parser("status")
    deployment = commands.add_parser("record")
    deployment.add_argument("tag")
    deployment.add_argument("state", choices=["switched", "boot-verified"])
    push = commands.add_parser("push")
    push.add_argument("remote", nargs="?")
    push.add_argument("url", nargs="?")
    reference = commands.add_parser("reference")
    reference.add_argument("stage")
    args = parser.parse_args()
    lines = []
    if args.command in ["push", "reference"]:
        lines = sys.stdin.read().splitlines()
        if args.command == "reference" and (
            args.stage != "prepared" or not any(line.split()[-1].startswith("refs/tags/v") for line in lines)
        ):
            return
    workflow = Workflow(getattr(args, "tools", None))
    if args.command == "install":
        workflow.install()
    elif args.command == "syntax":
        workflow.syntax(args.paths)
    elif args.command == "statix":
        workflow.statix(args.paths)
    elif args.command == "check":
        if args.history or args.audit_history:
            workflow.scan_history(git("rev-parse", "HEAD"), audit=args.audit_history)
        elif args.fast:
            workflow.fast()
        else:
            workflow.check()
    elif args.command == "verify":
        print(json.dumps(workflow.verify(args.ref, args.build), indent=2))
    elif args.command == "create":
        workflow.create(args.notes, args.version)
    elif args.command == "next-version":
        print(workflow.version())
    elif args.command == "record":
        workflow.deployment(args.tag, args.state)
    elif args.command == "status":
        for path in sorted((workflow.state / "releases").glob("*/release.json")):
            print(path.read_text())
    elif args.command == "push":
        workflow.push(lines)
    elif args.command == "reference":
        workflow.references(lines)


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, ValueError, OSError, subprocess.CalledProcessError) as error:
        print(f"dotfiles: {error}", file=sys.stderr)
        sys.exit(1)
