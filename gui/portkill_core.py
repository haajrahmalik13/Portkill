"""Talks to the portkill script: lists the ports in use and frees them.

No window code lives here, so it can be tested without a screen.
The GUI (portkill_gui.py) is built on top of these functions.
"""

import os
import shutil
import subprocess
from dataclasses import dataclass

HERE = os.path.dirname(os.path.abspath(__file__))


@dataclass
class Port:
    port: int
    pid: int
    program: str  # "" if unknown
    uptime: str   # e.g. "2h 14m", "" if unknown
    folder: str   # full path, "" if unknown

    @property
    def is_dev(self):
        """A dev server is anything started from a real project folder.
        System services and apps run from "/" (or we can't tell)."""
        return self.folder not in ("", "/")


def find_portkill():
    """Path to the portkill script: $PORTKILL, the copy in this repo,
    or one installed on the PATH. None if there isn't one."""
    candidates = [
        os.environ.get("PORTKILL"),
        os.path.join(HERE, "..", "portkill"),
        shutil.which("portkill"),
    ]
    for path in candidates:
        if path and os.path.isfile(path) and os.access(path, os.X_OK):
            return os.path.abspath(path)
    return None


def parse_plain(text):
    """Turn `portkill --list --plain` output into Port objects.

    Each line is: port <tab> pid <tab> program <tab> uptime <tab> folder,
    with "-" for anything unknown.
    """
    rows = []
    for line in text.splitlines():
        parts = line.split("\t")
        if len(parts) != 5 or not parts[0].isdigit() or not parts[1].isdigit():
            continue
        port, pid, program, uptime, folder = (p if p != "-" else "" for p in parts)
        rows.append(Port(int(port), int(pid), program, uptime, folder))
    return rows


def _env():
    env = dict(os.environ, NO_COLOR="1")
    # lsof lives in /usr/sbin, which apps started from Finder may not have.
    env["PATH"] = env.get("PATH", "") + os.pathsep + "/usr/sbin" + os.pathsep + "/sbin"
    return env


def list_ports(portkill):
    """Every listening port, as a list of Port."""
    result = subprocess.run(
        [portkill, "--list", "--plain"],
        capture_output=True, text=True, env=_env(),
        stdin=subprocess.DEVNULL, timeout=30,
    )
    return parse_plain(result.stdout)


def free_port(portkill, port, force=False):
    """Free a port without asking (the GUI asks first).

    Returns (ok, message): ok is True if the port ended up free.
    """
    args = [portkill, "--yes"] + (["--force"] if force else []) + [str(port)]
    result = subprocess.run(
        args, capture_output=True, text=True, env=_env(),
        stdin=subprocess.DEVNULL, timeout=60,
    )
    output = (result.stdout + result.stderr).strip()

    if "couldn't kill" in output:
        return False, "Port {} needs admin rights. In a terminal, run: sudo portkill {}".format(port, port)

    # the last line is the verdict, e.g. "port 3000 is free"
    last = output.splitlines()[-1] if output else ""
    if last.startswith("portkill: "):
        last = last[len("portkill: "):]
    return result.returncode == 0, last
