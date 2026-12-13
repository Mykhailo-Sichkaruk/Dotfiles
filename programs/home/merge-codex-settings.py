"""Merge Nix-owned settings without importing the user's writable config into Nix."""

from collections.abc import Mapping
import os
from pathlib import Path
import sys
import tempfile

import tomlkit


def merge_table(target, updates):
    for key, value in updates.items():
        if isinstance(value, Mapping):
            if key not in target or not isinstance(target[key], Mapping):
                target[key] = tomlkit.table()
            merge_table(target[key], value)
        else:
            target[key] = value


def merge_settings(source, target):
    source, target = Path(source), Path(target)
    updates = tomlkit.parse(source.read_text())
    original = target.read_text() if target.exists() else ""
    if target.is_symlink() and not target.exists():
        raise FileNotFoundError(f"Refusing to replace a dangling config symlink: {target}")
    settings = tomlkit.parse(original)
    # Nix owns the full server list and each server's transport settings.
    settings.pop("mcp_servers", None)
    merge_table(settings, updates)
    result = tomlkit.dumps(settings)
    if result == original and not target.is_symlink():
        return

    target.parent.mkdir(parents=True, exist_ok=True)
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(
            mode="w", dir=target.parent, prefix=".config.toml.nix-", delete=False
        ) as output:
            temporary = Path(output.name)
            os.fchmod(output.fileno(), 0o600)
            output.write(result)
            output.flush()
            os.fsync(output.fileno())
        # Replace a former Stow symlink, preserving its original repository file.
        os.replace(temporary, target)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)


if __name__ == "__main__":
    merge_settings(*sys.argv[1:])
