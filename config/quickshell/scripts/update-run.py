#!/usr/bin/env python3
# Runs an update for the updates panel (services/software/UpdateRun.qml): yay on a terminal of its own, which nobody
# sees. What it prints becomes a state (the step, each package's progress, what it asks), told to the panel over a
# socket, and the panel's answers are typed back. Started in a unit of its own: the shell can reload, restart or be
# updated meanwhile, pacman is never stopped halfway, and the panel finds the update again.
#
#   update-run.py SOCKET PACKAGES COMMAND...      PACKAGES: JSON, [{"name", "from", "to", "aur"}, ...]
#
# To the panel, one JSON per line: {"state": {...}} and {"log": ["line", ...]}
# From it: {"do": "answer", "id", "text"}, {"do": "cancel"}, {"do": "dismiss"} (the result was seen: ends)

import codecs
import contextlib
import fcntl
import json
import os
import pty
import re
import secrets
import select
import signal
import socket
import struct
import subprocess
import sys
import termios
import time

SOCKET, PACKAGES, COMMAND = sys.argv[1], json.loads(sys.argv[2]), sys.argv[3:]

TELL_EVERY = 0.08           # s, between two states
LINGER = 1800               # s, how long the result waits for a panel to see it
LOG_KEPT = 1500             # lines
QUIET = 0.3                 # s without a word before an unfinished line is a question
SILENT = 15                 # s without a word after something that looks like a question: it is one

# sudo's prompt: told from everything else by a word nothing else prints
SUDO_PROMPT = f"@@password-{secrets.token_hex(8)}@@"

# what needs more than a new login once it's updated
NEEDS_REBOOT = re.compile(r"linux(-lts|-zen|-hardened)?|linux-firmware.*|nvidia(-.*)?|lib32-nvidia-utils|systemd(-libs)?|glibc|amd-ucode|intel-ucode|dbus(-broker)?")

MOVES = re.compile(r"\x1b\[\d*[EF]")                                    # the cursor, up or down: another line
ESCAPES = re.compile(r"\x1b(\[[0-9;?]*[ -/]*[@-~]|\][^\x07\x1b]*(\x07|\x1b\\)|[()][A-Z0-9]|[^\[\]()])|[\x00-\x08\x0b\x0c\x0e-\x1a]")
DOWNLOAD = re.compile(r"^ (\S.*?)\s{2,}[\d.]+ +[KMGT]?i?B\s+([\d.]+ +[KMGT]?i?B)/s\s.*?(\d+)%$")
TOTAL = re.compile(r"^Total \((\d+)/(\d+)\)$")
COUNTED = re.compile(r"^\((\d+)/(\d+)\) (.+?)(?:\s+\[.*\]\s*(\d+)%)?$")
CHANGING = re.compile(r"^(upgrading|installing|reinstalling|downgrading|removing) (\S+)$")
CURL = re.compile(r"^\s*(\d{1,3}) +[\d.]+[kMGT]? +\d{1,3} +[\d.]+[kMGT]? ")
TARGETS = re.compile(r"^AUR (?:Explicit|Dependency|Make Dependency|Check Dependency)\b.*?\(\d+\): (.+)$")
# asked by yay or pacman, but said already in the panel
AGREED = re.compile(r"Proceed with (installation|download|install)\?")
YESNO = re.compile(r"\[(Y/n|y/N)\]$")
CHOICE = re.compile(r"Enter a (number|selection).*:$")

TITLES = {
    "auth": "Waiting for your password",
    "sync": "Looking for what's new",
    "download": "Downloading",
    "check": "Checking packages",
    "install": "Installing",
    "hooks": "Finishing up",
    "build": "Building",
    "done": "Done",
    "failed": "Something went wrong",
    "cancelled": "Cancelled",
}


class Update:
    def __init__(self):
        self.pkgs = {p["name"]: {"name": p["name"], "from": p["from"], "to": p["to"], "aur": p["aur"], "state": "queued", "pct": 0} for p in PACKAGES}
        self.asked = set(self.pkgs)
        self.phase = "auth"
        self.detail = ""
        self.speed = ""
        self.question = None
        self.questions = 0
        self.wrong = False
        self.cancelling = False
        self.error = ""
        self.notices = []
        self.started = time.time()
        self.ended = 0
        self.reboot = False
        self.downloaded = 0.0
        self.hooked = 0.0
        self.progress = 0.0
        self.building = ""
        self.sourced = False        # yay has fetched the AUR packages' sources, which it does before anything else
        self.aur_targets = set()
        self.recent = []            # the last lines, for what a question is about
        self.log = []
        self.unsent = []
        self.dirty = True

    # ---------- what's told ----------

    def finished(self):
        return self.ended > 0

    def can_cancel(self):
        return not self.finished() and self.phase not in ("check", "install", "hooks")

    def overall(self):
        steps = {"queued": 0, "downloading": 0.2, "downloaded": 0.2, "building": 0.5, "built": 0.8, "installing": 0.9, "done": 1, "failed": 1}
        repo = [p for p in self.pkgs.values() if not p["aur"]]
        aur = [p for p in self.pkgs.values() if p["aur"]]
        parts = []
        if repo:
            put = sum(1 if p["state"] == "done" else p["pct"] / 100 if p["state"] == "installing" else 0 for p in repo) / len(repo)
            parts.append((1.0, 0.45 * self.downloaded + 0.45 * put + 0.10 * self.hooked))
        if aur:
            parts.append((min(1.0, 0.5 * len(aur)), sum(steps[p["state"]] for p in aur) / len(aur)))
        value = sum(w * f for w, f in parts) / sum(w for w, _ in parts) if parts else 0
        # never back, and full only once it's over
        self.progress = 1.0 if self.phase == "done" else max(self.progress, min(value, 0.99))
        return self.progress

    def state(self):
        return {
            "phase": self.phase,
            "title": "Cancelling" if self.cancelling and not self.finished() else TITLES[self.phase],
            "detail": self.detail,
            "speed": self.speed if self.phase == "download" else "",
            "progress": round(self.overall(), 4),
            "pkgs": list(self.pkgs.values()),
            "question": self.question,
            "error": self.error,
            "notices": self.notices,
            "started": self.started,
            "ended": self.ended,
            "finished": self.finished(),
            "canCancel": self.can_cancel(),
            "reboot": self.reboot,
        }

    def say(self, line):
        # a progress bar's line takes the place of the one before it
        self.log.append(line)
        del self.log[:-LOG_KEPT]
        self.unsent.append(line)

    # ---------- what yay prints ----------

    def pkg(self, name, aur=False):
        if name not in self.pkgs:
            self.pkgs[name] = {"name": name, "from": "", "to": "", "aur": aur, "state": "queued", "pct": 0}
        return self.pkgs[name]

    def enter(self, phase, detail=""):
        self.phase = phase
        self.detail = detail

    # the ones being installed are: something else has begun
    def settle(self):
        for p in self.pkgs.values():
            if p["state"] == "installing":
                p["state"], p["pct"] = "done", 100

    # a whole line, or a progress bar's as it is now
    def line(self, text, partial):
        self.dirty = True
        if not text.strip():
            return
        if not partial:
            self.recent = (self.recent + [text])[-12:]
            self.say(text)

        if text.startswith("Sorry, try again"):
            self.wrong = True
        elif text.startswith(":: Synchronizing package databases"):
            if self.phase in ("auth", "sync"):
                self.enter("sync")
        elif text.startswith(":: Searching"):
            self.enter("sync", "Reading the AUR" if "AUR" in text else "Comparing versions")
        elif text.startswith(("resolving dependencies", "looking for conflicting")):
            self.detail = text.rstrip(".").capitalize()
        elif re.match(r"^:: \(\d+/\d+\) Parsing SRCINFO", text):
            self.sourced = True
        elif text.startswith(":: Retrieving packages"):
            self.building = ""
            self.enter("download")
        elif text.startswith(":: Processing package changes"):
            self.downloaded = 1.0
            self.enter("install")
        elif text.startswith(":: Running post-transaction hooks"):
            self.settle()
            self.enter("hooks")
        elif m := TARGETS.match(text):
            for full in m[1].split(", "):
                # "name-version-release", or "base (name name)-version-release"
                name = "-".join(full.split("-")[:-2]) or full
                names = name.rstrip(")").split(" (", 1)[1].split() if " (" in name else [name]
                for name in names:
                    self.aur_targets.add(name)
                    self.pkg(name, True)
        elif m := COUNTED.match(text):
            self.counted(int(m[1]), int(m[2]), m[3].strip(), m[4])
        elif self.phase == "download" and not self.building and (m := DOWNLOAD.match(text)):
            self.download(m[1], m[2], int(m[3]))
        elif text.startswith("==> Making package: "):
            self.settle()
            self.building = text.split()[3]
            self.speed = ""
            self.enter("build" if self.sourced else "download", self.building)
            self.build_state("downloading", 0)
        elif text.startswith(("==> ERROR", "error:")) or re.match(r"^ -> (error|failed)", text):
            self.error = re.sub(r"^(==> ERROR:|error:| ->)\s*", "", text)
        elif text.startswith("sudo: "):
            self.error = text[6:]
        elif text.startswith("warning:") and re.search(r"\.pac(new|save|orig)\b", text):
            self.notices.append(text[8:].strip())
        elif self.building and self.phase in ("build", "download"):
            self.build(text)

    def counted(self, i, n, what, pct):
        pct = int(pct) if pct else 0
        if m := CHANGING.match(what):
            p = self.pkgs.get(m[2])
            if p is None and m[1] != "removing":
                p = self.pkg(m[2])
            if f"{m[1].capitalize()} {m[2]}" != self.detail:
                self.settle()
                self.say(f"({i}/{n}) {what}")
            self.enter("install", f"{m[1].capitalize()} {m[2]}")
            if p:
                p["state"], p["pct"] = "installing", pct
                if pct == 100:
                    p["state"] = "done"
        elif re.match(r"checking|loading", what):
            self.downloaded = 1.0
            for p in self.pkgs.values():
                if p["state"] == "downloading" and not p["aur"]:
                    p["state"] = "downloaded"
            self.enter("check", what.capitalize())
        elif self.phase == "hooks":
            self.hooked = i / n
            self.detail = what.rstrip(".")

    def download(self, what, speed, pct):
        self.speed = re.sub(r" +", " ", speed) + "/s"
        if m := TOTAL.match(what):
            self.downloaded = pct / 100
            self.detail = f"{m[1]} of {m[2]} packages"
            return
        # "name-version-release-arch"
        p = self.pkgs.get("-".join(what.split("-")[:-3]))
        if p and p["state"] in ("queued", "downloading"):
            p["state"], p["pct"] = ("downloaded", 100) if pct == 100 else ("downloading", pct)

    # `building` is the package's base: a split package's parts go by other names
    def build_state(self, state, pct):
        p = self.pkgs.get(self.building)
        order = ["queued", "downloading", "building", "built"]
        # yay runs makepkg several times over: never back
        if p and p["state"] in order and order.index(state) >= order.index(p["state"]):
            p["state"], p["pct"] = state, pct

    def build(self, text):
        if m := CURL.match(text):
            self.build_state("downloading", min(100, int(m[1])))
        elif m := re.match(r"^==> (.+?)\.*$", text):
            self.detail = f"{self.building} · {m[1]}"
            if re.match(r"Starting|Extracting|Making|Entering", m[1]):
                self.build_state("building", 0)
            elif m[1].startswith("Finished making"):
                self.build_state("built", 0)

    # ---------- what it asks ----------

    def ask(self, kind, text, default="", context=(), answers=None):
        self.questions += 1
        self.question = {"id": self.questions, "kind": kind, "text": text, "default": default, "context": list(context), "error": ""}
        self.answers = answers      # what's typed for yes and no, when that isn't y and n
        self.dirty = True

    # the unfinished line at the end of what's printed; returns what to type at once, None to wait
    # hidden: what's typed isn't shown; secret: by a program that reads lines (sudo, while its command runs, doesn't)
    def prompt(self, tail, hidden, secret, quiet):
        text = tail.strip()
        if self.question or self.finished() or not text or quiet < QUIET:
            return None
        silent = quiet > SILENT
        if text.endswith(SUDO_PROMPT):
            if hidden:
                self.ask("password", "Your password")
                self.question["error"] = "Wrong password, try again" if self.wrong else ""
                self.wrong = False
            return None
        if secret and silent:
            self.ask("secret", text)
            return None
        if m := YESNO.search(text):
            if AGREED.search(text):
                return "y"
            self.ask("yesno", re.sub(r"^:: ", "", text[:m.start()].strip()), "y" if m[1] == "Y/n" else "n", self.about())
            return None
        if CHOICE.search(text):
            self.ask("text", text.rstrip(":"), "", self.about())
            return None
        if text == "==>":
            # yay's menus: the diffs are the panel's, but not those of what nobody picked
            if any("Diffs to show" in r for r in self.recent[-3:]):
                extra = sorted(self.aur_targets - self.asked)
                if not extra:
                    return "N"
                self.ask("yesno", "This also builds " + ", ".join(extra) + " from the AUR. Go on?", "n", answers=("N", "Ab"))
                return None
            self.ask("text", next((r[4:] for r in reversed(self.recent) if r.startswith("==> ")), "yay asks"), "", self.about())
            return None
        if silent and text[-1] in ":?>]":
            self.ask("text", text, "", self.about())
        return None

    # the lines just before, back to the start of their paragraph
    def about(self):
        out = []
        for line in reversed(self.recent[-8:]):
            if line.startswith((":: Retr", ":: Sync", ":: Start", "(")):
                break
            out.insert(0, line)
            if line.startswith("::"):
                break
        return out

    def answer(self, qid, text):
        q = self.question
        if not q or q["id"] != qid:
            return None
        self.question = None
        self.dirty = True
        if q["kind"] == "yesno" and self.answers:
            self.cancelling = text != "y"
            return self.answers[1 if self.cancelling else 0]
        # one line, whatever is in it
        return text.replace("\r", "").replace("\n", "")

    # ---------- the end ----------

    def end(self, code):
        self.question = None
        installed = {}
        with contextlib.suppress(OSError, subprocess.SubprocessError):
            out = subprocess.run(["pacman", "-Q"], capture_output=True, text=True, timeout=30, check=False).stdout
            installed = dict(row.split(" ", 1) for row in out.splitlines() if " " in row)
        for p in self.pkgs.values():
            # gone: replaced by another
            changed = not p["from"] or installed.get(p["name"]) != p["from"]
            p["state"] = "done" if changed and (p["from"] or p["state"] in ("done", "installing")) else "queued" if self.cancelling else "failed"
            p["pct"] = 100 if p["state"] == "done" else 0
        # what was only met on the way isn't a failure
        for name in [n for n, p in self.pkgs.items() if n not in self.asked and p["state"] != "done"]:
            del self.pkgs[name]
        done = [p["name"] for p in self.pkgs.values() if p["state"] == "done"]
        complete = all(p["state"] == "done" for p in self.pkgs.values())
        self.reboot = any(NEEDS_REBOOT.fullmatch(n) for n in done) or not os.path.isdir(f"/usr/lib/modules/{os.uname().release}")
        self.ended = time.time()
        if code == 0 and complete:
            self.enter("done")
            self.error = ""
        elif self.cancelling:
            self.enter("cancelled")
            self.error = ""
        else:
            self.enter("failed")
            self.error = self.error or (f"yay ended with status {code}" if code else "Some packages weren't updated")
        self.dirty = True


def spawn():
    pid, fd = pty.fork()
    if pid == 0:
        env = dict(os.environ, LC_ALL="C.UTF-8", TERM="xterm", SUDO_PROMPT=SUDO_PROMPT, PAGER="cat", GIT_PAGER="cat")
        # the password once, at the start: yay's --sudoloop keeps it
        os.execvpe("sh", ["sh", "-c", 'sudo -v && exec "$@"', "sh", *COMMAND], env)
    fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 50, 200, 0, 0))
    return pid, fd


# no suspend nor shutdown until its input is closed
def inhibit():
    with contextlib.suppress(OSError):
        return subprocess.Popen(
            ["systemd-inhibit", "--what=shutdown:sleep", "--mode=block", "--who=Updates", "--why=Installing updates", "cat"],
            stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return None


def main():
    update = Update()
    with contextlib.suppress(FileNotFoundError):
        os.unlink(SOCKET)
    server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    os.umask(0o077)
    server.bind(SOCKET)
    server.listen(4)
    os.umask(0o022)
    inode = os.stat(SOCKET).st_ino

    # asked to stop (the session ends): not before pacman is done. A handler, as what's ignored is by its children too
    signal.signal(signal.SIGTERM, lambda *_: leave() if update.finished() else None)

    pid, fd = spawn()
    inhibitor = inhibit()
    decoder = codecs.getincrementaldecoder("utf-8")("replace")
    clients = {}                    # socket -> what it has sent of its next line
    pending = ""                    # the line being printed
    heard = told = time.time()
    shown = None

    def send(client, message):
        try:
            client.sendall(json.dumps(message).encode() + b"\n")
        except OSError:
            clients.pop(client, None)
            client.close()

    def tell():
        nonlocal told
        told = time.time()
        update.dirty = False
        lines, update.unsent = update.unsent, []
        for client in list(clients):
            send(client, {"state": update.state()})
            if lines and client in clients:
                send(client, {"log": lines})

    def write(text):
        if fd is not None:
            with contextlib.suppress(OSError):
                os.write(fd, text.encode() + b"\n")

    # yay has ended, with this status
    def over(status):
        nonlocal fd
        os.close(fd)
        fd = None
        if inhibitor:
            inhibitor.stdin.close()
            inhibitor.wait()
        update.end(os.waitstatus_to_exitcode(status))

    # what's typed isn't shown on the terminal, and whether it's read by the line
    def typing():
        try:
            flags = termios.tcgetattr(fd)[3]
        except termios.error:
            return False, False
        return not flags & termios.ECHO, not flags & termios.ECHO and bool(flags & termios.ICANON)

    def feed(text):
        nonlocal pending, shown
        pending = MOVES.sub("\n", pending + text)
        # an escape cut in two waits for its end
        cut = len(pending)
        esc = pending.rfind("\x1b", max(0, len(pending) - 32))
        if esc >= 0 and not ESCAPES.match(pending, esc):
            cut = esc
        # and so does a \r, whose \n may be still to come
        while cut and pending[cut - 1] == "\r":
            cut -= 1
        body, rest = ESCAPES.sub("", pending[:cut]), pending[cut:]
        # a \r alone is a progress bar drawn again
        parts = re.split(r"(\r+\n|\r|\n)", body)
        pending = parts[-1] + rest
        for i in range(0, len(parts) - 1, 2):
            bar = "%" in parts[i][-5:] or parts[i + 1] == "\r"
            if parts[i] and parts[i] != shown:
                shown = parts[i]
                update.line(parts[i].rstrip().replace(SUDO_PROMPT, "[sudo] password:"), bar)
        # a bar's last state has no end of line until the next one begins
        if pending.endswith("%"):
            update.line(pending.rstrip(), True)

    def leave():
        with contextlib.suppress(OSError):
            if os.stat(SOCKET).st_ino == inode:
                os.unlink(SOCKET)
        sys.exit(0)

    def command(message):
        nonlocal pending
        what = message.get("do")
        if what == "answer":
            text = update.answer(message.get("id"), str(message.get("text", "")))
            if text is not None:
                pending = ""
                write(text)
        elif what == "cancel" and update.can_cancel():
            update.cancelling = True
            update.question = None
            update.dirty = True
            pending = ""
            with contextlib.suppress(OSError):
                os.write(fd, b"\x03")
        elif what == "dismiss" and update.finished():
            leave()

    while True:
        now = time.time()
        wait = max(0, told + TELL_EVERY - now) if update.dirty else QUIET if pending else 1
        ready, _, _ = select.select([server, *clients, *([fd] if fd is not None else [])], [], [], wait)

        if server in ready:
            tell()
            client, _ = server.accept()
            client.settimeout(2)
            clients[client] = b""
            send(client, {"log": update.log, "fresh": True})
            send(client, {"state": update.state()})

        for client in [c for c in ready if c in clients]:
            try:
                data = client.recv(65536)
            except OSError:
                data = b""
            if not data:
                clients.pop(client).close()
                continue
            *lines, clients[client] = (clients[client] + data).split(b"\n")
            for line in lines:
                with contextlib.suppress(ValueError, AttributeError):
                    command(json.loads(line))

        if fd is not None and fd in ready:
            try:
                data = os.read(fd, 65536)
            except OSError:
                data = b""
            if data:
                heard = time.time()
                feed(decoder.decode(data))
            else:
                over(os.waitpid(pid, 0)[1])
        elif fd is not None:
            # ended, but something it started still holds the terminal (a daemon): its end of file would never come
            ended, status = os.waitpid(pid, os.WNOHANG)
            if ended:
                # its last words, if they came after the select
                with contextlib.suppress(OSError):
                    while select.select([fd], [], [], 0)[0] and (data := os.read(fd, 65536)):
                        feed(decoder.decode(data))
                over(status)

        if fd is not None:
            typed = update.prompt(ESCAPES.sub("", pending), *typing(), time.time() - heard)
            if typed is not None:
                pending = ""
                write(typed)

        if update.dirty and time.time() - told >= TELL_EVERY:
            tell()
        if update.finished() and time.time() - update.ended > LINGER:
            leave()


if __name__ == "__main__":
    signal.signal(signal.SIGPIPE, signal.SIG_IGN)
    main()
