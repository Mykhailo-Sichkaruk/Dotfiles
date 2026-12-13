"""Publish a verified, process-scoped Traefik route through a local socket."""

import argparse
import http.client
import ipaddress
import json
import os
from pathlib import Path
import re
import secrets
import select
import signal
import socket
import subprocess
import sys
import threading
import time
from urllib.parse import urlsplit


ROUTE_HEADER = "X-Private-Link-Route"


def receive(stream):
    line = stream.readline(16384)
    if not line.endswith(b"\n"):
        raise ValueError("incomplete registration request")
    return json.loads(line)


def send(stream, **message):
    stream.write(json.dumps(message).encode() + b"\n")
    stream.flush()


class Route:
    def __init__(self, spec, zone):
        alias = spec["alias"]
        if not re.fullmatch(r"[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?", alias):
            raise ValueError("choose a lowercase DNS label as the alias")
        self.host = f"{alias}.laptop.{zone}"
        self.name = f"share-{alias}"
        self.registration = secrets.token_hex(16)
        self.address = str(ipaddress.IPv4Address(spec.get("address", "127.0.0.1")))
        if not ipaddress.IPv4Address(self.address).is_loopback:
            raise ValueError("the upstream must use an IPv4 loopback address")
        self.port = spec["port"]
        if type(self.port) is not int or not 1 <= self.port <= 65535:
            raise ValueError("choose a valid upstream port")
        self.path = spec.get("checkPath", "/")
        if not re.fullmatch(r"/[!-~]*", self.path) or urlsplit(self.path).netloc:
            raise ValueError("the check path must be a local HTTP path")
        self.expected = spec["expect"].encode()
        if not self.expected.strip():
            raise ValueError("provide a response marker unique to the app")
        self.upstream_host = spec.get("upstreamHost")
        if self.upstream_host is not None and not re.fullmatch(
            r"[a-zA-Z0-9.-]+(?::[0-9]{1,5})?", self.upstream_host
        ):
            raise ValueError("invalid upstream Host header")

    def probe(self, gateway=None):
        address, port = (gateway, 80) if gateway else (self.address, self.port)
        host = self.host if gateway else (self.upstream_host or self.host)
        connection = http.client.HTTPConnection(address, port, timeout=1)
        try:
            connection.request("GET", self.path, headers={"Host": host})
            response = connection.getresponse()
            if gateway and response.getheader(ROUTE_HEADER) != self.registration:
                return False
            return 200 <= response.status < 300 and self.expected in response.read(2**20)
        except (OSError, http.client.HTTPException):
            return False
        finally:
            connection.close()

    def write(self, directory):
        name = self.name
        config = (
            f"[http.routers.{name}]\n"
            f'rule = "Host(`{self.host}`)"\n'
            'entryPoints = ["private-web"]\n'
            f'service = "{name}"\n'
            f'middlewares = ["{name}"]\n'
            f"[http.middlewares.{name}.headers.customResponseHeaders]\n"
            f'{ROUTE_HEADER} = "{self.registration}"\n'
        )
        if self.upstream_host:
            config += (
                f"[http.middlewares.{name}.headers.customRequestHeaders]\n"
                f'Host = "{self.upstream_host}"\n'
            )
        config += (
            f"[[http.services.{name}.loadBalancer.servers]]\n"
            f'url = "http://{self.address}:{self.port}"\n'
        )
        temporary = directory / f".{name}.tmp"
        temporary.write_text(config)
        os.replace(temporary, directory / f"{name}.toml")


def wait_for(client, probe, error):
    deadline = time.monotonic() + 15
    while True:
        if select.select([client], [], [], 0)[0]:
            raise ValueError("the publisher disconnected")
        if probe():
            return
        if time.monotonic() >= deadline:
            raise ValueError(error)
        time.sleep(0.2)


class Registry:
    def __init__(self, paths, gateway, zone):
        self.paths = paths
        self.gateway = gateway
        self.zone = zone
        self.lock = threading.Lock()
        self.routes = {}

    def handle(self, client):
        with client, client.makefile("rwb") as stream:
            client.settimeout(20)
            try:
                request = receive(stream)
                if request.get("list"):
                    with self.lock:
                        hosts = sorted(
                            route.host for route, active in self.routes.values() if active
                        )
                    send(stream, hosts=hosts)
                else:
                    self.publish(client, stream, Route(request["route"], self.zone))
            except (OSError, ValueError, TypeError, KeyError, AttributeError) as error:
                try:
                    send(stream, error=str(error))
                except OSError:
                    pass

    def publish(self, client, stream, route):
        with self.lock:
            if route.name in self.routes:
                raise ValueError(f"{route.host} is already registered")
            self.routes[route.name] = (route, False)
        try:
            send(stream, claimed=True)
            if receive(stream) != {"ready": True}:
                raise ValueError("the publisher did not start")
            wait_for(client, route.probe, "the loopback app did not return the expected response")
            route.write(self.paths)
            wait_for(
                client,
                lambda: route.probe(self.gateway),
                "the route did not return the expected response through Traefik",
            )
            with self.lock:
                self.routes[route.name] = (route, True)
            send(stream, url=f"http://{route.host}")
            client.settimeout(5)
            while True:
                try:
                    client.recv(1)
                    break
                except TimeoutError:
                    if not route.probe():
                        raise ValueError("the app stopped returning the expected response")
        finally:
            with self.lock:
                (self.paths / f"{route.name}.toml").unlink(missing_ok=True)
                self.routes.pop(route.name)


def broker(paths, gateway, zone):
    # The socket is owned by systemd and accessible only to the publishing user.
    if os.environ.get("LISTEN_PID") != str(os.getpid()) or os.environ.get("LISTEN_FDS") != "1":
        raise ValueError("registration must be started by its socket unit")
    registry = Registry(paths, gateway, zone)
    with socket.socket(fileno=3) as listener:
        for path in paths.glob("share-*.toml"):
            path.unlink()
        while True:
            client, _ = listener.accept()
            threading.Thread(target=registry.handle, args=(client,), daemon=True).start()


def result(stream, field):
    reply = receive(stream)
    if "error" in reply:
        raise ValueError(reply["error"])
    return reply[field]


def share(client, stream, spec, command, zone):
    route = Route(spec, zone)
    process = None
    send(stream, route=spec)
    result(stream, "claimed")
    try:
        if command:
            with socket.socket() as test:
                if test.connect_ex((route.address, route.port)) == 0:
                    raise ValueError("the upstream port is already in use")
            process = subprocess.Popen(command)
        send(stream, ready=True)
        print(result(stream, "url"), flush=True)
        while process is None or process.poll() is None:
            readable, _, _ = select.select([client], [], [], 0.25)
            if readable:
                if not client.recv(1, socket.MSG_PEEK):
                    raise ValueError("the registration service stopped")
                result(stream, "url")
        return process.returncode
    finally:
        if process and process.poll() is None:
            process.terminate()
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()


def interrupted(_signal, _frame):
    raise KeyboardInterrupt


def main():
    socket_path, zone, *arguments = sys.argv[1:]
    parser = argparse.ArgumentParser(prog="private-link")
    commands = parser.add_subparsers(dest="action", required=True)
    commands.add_parser("list", help="show verified active routes")
    register = commands.add_parser("share", help="publish a route while this command runs")
    register.add_argument("profile", type=Path)
    register.add_argument("command", nargs=argparse.REMAINDER)
    server = commands.add_parser("broker")
    server.add_argument("routes", type=Path)
    server.add_argument("address", type=Path)
    args = parser.parse_args(arguments)

    signal.signal(signal.SIGTERM, interrupted)
    try:
        if args.action == "broker":
            broker(args.routes, args.address.read_text().strip(), zone)
        else:
            with socket.socket(socket.AF_UNIX) as client:
                client.settimeout(40)
                client.connect(socket_path)
                with client.makefile("rwb") as stream:
                    if args.action == "list":
                        send(stream, list=True)
                        for host in result(stream, "hosts"):
                            print(host)
                    else:
                        command = args.command
                        if command[:1] == ["--"]:
                            command = command[1:]
                        return share(client, stream, json.loads(args.profile.read_text()), command, zone)
    except KeyboardInterrupt:
        return 130
    except (OSError, ValueError, TypeError, KeyError, AttributeError) as error:
        print(f"private-link: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
