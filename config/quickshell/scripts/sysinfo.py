#!/usr/bin/env python3
# The machine and the desktop for the settings' About page (modules/hub/system/HubAbout.qml), neofetch-like: one
# "key<TAB>value" line each, "Title" first (user@host). A value that can't be found comes out empty, and the page
# leaves that row out. Read from /proc, /etc and /sys where it's there; the versions from the programs themselves.

import json
import os
import platform
import re
import shutil
import subprocess


def run(*cmd):
    """A program's output, "" when it isn't there or fails."""
    try:
        out = subprocess.run(cmd, capture_output=True, text=True, timeout=10, check=False)
        return out.stdout if out.returncode == 0 else ""
    except (OSError, subprocess.TimeoutExpired):
        return ""


def read(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            return f.read().strip()
    except OSError:
        return ""


def words(text, first, last):
    """Words first to last (from 0) of the first line."""
    return " ".join(text.split("\n")[0].split()[first:last + 1])


def os_name():
    for line in read("/etc/os-release").split("\n"):
        if line.startswith("PRETTY_NAME="):
            return line.split("=", 1)[1].strip('"')
    return ""


def host():
    """A laptop's model; a desktop's motherboard, whose product name is often a placeholder."""
    dmi = "/sys/devices/virtual/dmi/id/"
    model = ""
    if read(dmi + "chassis_type") in ("8", "9", "10", "14", "31", "32"):
        # Lenovo's product name is a code (82XN), the model is in the version
        model = read(dmi + ("product_version" if read(dmi + "sys_vendor") == "LENOVO" else "product_name"))
    return model or read(dmi + "board_name")


def gpu():
    name = run("nvidia-smi", "--query-gpu=name", "--format=csv,noheader").split("\n")[0].strip()
    if name:
        return name
    for line in run("lspci").split("\n"):
        if "VGA" in line or "3D" in line:
            return line.split(":", 2)[-1].strip()
    return ""


def packages():
    local = "/var/lib/pacman/local"
    count = sum(1 for e in os.scandir(local) if e.is_dir()) if os.path.isdir(local) else 0
    text = f"{count} (pacman)"
    if shutil.which("flatpak"):
        text += f", {len(run('flatpak', 'list', '--app').splitlines())} (flatpak)"
    return text


def shell():
    path = os.environ.get("SHELL", "")
    version = re.search(r"[0-9]+(\.[0-9]+)+", run(path, "--version")) if path else None
    return f"{os.path.basename(path)} {version.group(0) if version else ''}"


def cpu():
    model = re.search(r"^model name\s*:\s*(.*)$", read("/proc/cpuinfo"), re.MULTILINE)
    name = re.sub(r"\(R\)|\(TM\)", "", re.sub(r" [0-9]*-Core Processor", "", model.group(1))) if model else ""
    return f"{name} ({len(os.sched_getaffinity(0))})"


def memory():
    info = dict(re.findall(r"^(\w+):\s+(\d+) kB$", read("/proc/meminfo"), re.MULTILINE))
    total, available = int(info.get("MemTotal", 0)) * 1024, int(info.get("MemAvailable", 0)) * 1024
    return f"{(total - available) / 2**30:.1f} / {total / 2**30:.1f} GB"


def disk():
    used_size = run("df", "-h", "--output=used,size", "/").strip().split("\n")[-1].split()
    return " / ".join(used_size) if len(used_size) == 2 else ""


def monitors():
    try:
        return ", ".join(f"{m['width']}x{m['height']} @ {round(m['refreshRate'])} Hz"
                         for m in json.loads(run("hyprctl", "monitors", "-j") or "[]"))
    except (ValueError, KeyError, TypeError):
        return ""


rows = [
    ("Title", f"{os.environ.get('USER', '')}@{read('/etc/hostname') or platform.node()}"),
    ("OS", f"{os_name()} {platform.machine()}"),
    ("Host", host()),
    ("Kernel", platform.release()),
    ("Uptime", run("uptime", "-p").strip().removeprefix("up ")),
    ("Packages", packages()),
    ("Shell", shell()),
    ("WM", words(run("hyprctl", "version"), 0, 1)),
    ("Shell UI", f"Quickshell {words(run('qs', '--version'), 1, 1)}"),
    ("Terminal", words(run("kitty", "--version"), 0, 1)),
    ("CPU", cpu()),
    ("GPU", gpu()),
    ("Memory", memory()),
    ("Disk (/)", disk()),
    ("Monitors", monitors()),
]
for key, value in rows:
    print(f"{key}\t{value}")
