"""Read the host's private network profile and prepare runtime configuration."""

import ipaddress
import json
import os
from pathlib import Path
import re
import subprocess
import sys


def profile(path):
    try:
        info = path.stat()
    except FileNotFoundError:
        return None
    if info.st_uid != 0 or info.st_mode & 0o077:
        raise ValueError("the profile must be root-owned and private")
    settings = json.loads(path.read_text())
    networks = settings["networks"]
    if not isinstance(networks, list) or not networks or not all(
        re.fullmatch(r"[a-f0-9]{16}", item) for item in networks
    ):
        raise ValueError("invalid ZeroTier network list")
    if not re.fullmatch(r"zt[a-z0-9]{1,13}", settings["interface"]):
        raise ValueError("invalid ZeroTier interface")
    for field in ("laptopAddress", "phoneAddress"):
        address = ipaddress.IPv4Address(settings[field])
        if not address.is_private or address.is_loopback or address.is_unspecified:
            raise ValueError("invalid private overlay address")
        settings[field] = str(address)
    if settings["laptopAddress"] == settings["phoneAddress"]:
        raise ValueError("overlay addresses must be distinct")
    ports = settings.get("peerTcpPorts", [])
    if not isinstance(ports, list) or not all(
        type(port) is int and 1 <= port <= 65535 for port in ports
    ):
        raise ValueError("invalid peer TCP ports")
    for name, address in settings.get("hosts", {}).items():
        if not re.fullmatch(r"[a-z0-9-]+(?:\.[a-z0-9-]+)+", name):
            raise ValueError("invalid host alias")
        if not ipaddress.IPv4Address(address).is_loopback:
            raise ValueError("legacy host aliases must use loopback addresses")
    return settings


def join(settings, state):
    for network in settings["networks"]:
        (state / f"{network}.conf").touch(mode=0o600, exist_ok=True)


def firewall(settings):
    laptop = settings["laptopAddress"]
    peer = settings["phoneAddress"]
    interface = settings["interface"]
    tcp_ports = sorted({53, 80, *settings.get("peerTcpPorts", [])})
    for protocol, ports in (("tcp", tcp_ports), ("udp", [53])):
        for port in ports:
            target = ["-d", f"{laptop}/32", "-p", protocol, "--dport", str(port)]
            for match, verdict in (
                (["!", "-i", "lo"], "DROP"),
                (["-i", interface, "-s", f"{peer}/32"], "nixos-fw-accept"),
            ):
                subprocess.run(
                    ["iptables", "-w", "-I", "nixos-fw", *match, *target, "-j", verdict],
                    check=True,
                )


def write(path, content):
    staging = path.with_suffix(".tmp")
    staging.write_text(content)
    os.replace(staging, path)


def prepare(settings, runtime, zone):
    # The base dnsmasq configuration always listens on loopback.
    overlay_dns = runtime / "overlay.conf"
    traefik = runtime / "traefik.yaml"
    address = runtime / "address"
    for path in (overlay_dns, traefik, address):
        path.unlink(missing_ok=True)
    if settings is None:
        return
    laptop, phone = settings["laptopAddress"], settings["phoneAddress"]
    write(overlay_dns, (
        f"listen-address={laptop}\n"
        f"address=/laptop.{zone}/{laptop}\n"
        f"host-record=phone.{zone},{phone}\n"
        + "".join(
            f"local=/{name}/\nhost-record={name},{ip}\n"
            for name, ip in settings.get("hosts", {}).items()
        )
    ))
    write(traefik, (
        "entryPoints:\n"
        "  private-web:\n"
        f"    address: \"{laptop}:80\"\n"
        "providers:\n"
        "  file:\n"
        f"    directory: {runtime.parent / 'routes'}\n"
        "    watch: true\n"
    ))
    write(address, f"{laptop}\n")


def main():
    action, config_path, *arguments = sys.argv[1:]
    try:
        settings = profile(Path(config_path))
        if action == "prepare":
            prepare(settings, Path(arguments[0]), arguments[1])
        elif settings and action == "join":
            join(settings, Path(arguments[0]))
        elif settings and action == "firewall":
            firewall(settings)
    except (OSError, ValueError, TypeError, KeyError, AttributeError, subprocess.SubprocessError):
        print("private-link: could not read or apply its private network profile", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
