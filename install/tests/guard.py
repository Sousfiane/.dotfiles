# guard.sh's: a fake logind on a private bus (both of session-guard's buses), and what session-guard must do with it.
#   guard.py <session-guard> <work folder>
import os
import subprocess
import sys
import threading
import time

import dbus
import dbus.lowlevel
import dbus.mainloop.glib
import dbus.service
from gi.repository import GLib

guard, work = sys.argv[1:3]
MANAGER = "org.freedesktop.login1.Manager"
PROPERTIES = "org.freedesktop.DBus.Properties"
SESSION_PATH = "/org/freedesktop/login1/session/_31"
state = os.path.join(work, "run", "idle-inhibited")
lock_file = os.path.join(work, "locked")
drawn_file = os.path.join(work, "drawn")

dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()


class Logind(dbus.service.Object):
    blocked = ""
    held = None  # our end of the delay's pipe: its other end closed, it was let go

    @dbus.service.method(MANAGER, in_signature="ssss", out_signature="h")
    def Inhibit(self, what, who, why, mode):
        if (what, mode) != ("sleep", "delay"):
            raise dbus.DBusException("wrong inhibitor")
        self.held, theirs = os.pipe()
        os.set_blocking(self.held, False)
        fd = dbus.types.UnixFd(theirs)
        os.close(theirs)
        return fd

    @dbus.service.method(MANAGER, in_signature="s", out_signature="o")
    def GetSession(self, name):
        return dbus.ObjectPath(SESSION_PATH)

    @dbus.service.method(PROPERTIES, in_signature="ss", out_signature="v")
    def Get(self, interface, name):
        return self.blocked

    @dbus.service.signal(PROPERTIES, signature="sa{sv}as")
    def PropertiesChanged(self, interface, changed, gone):
        pass

    @dbus.service.signal(MANAGER, signature="b")
    def PrepareForSleep(self, sleeping):
        pass

    def delaying(self):
        if self.held is None:
            return False
        try:
            return os.read(self.held, 1) != b""
        except BlockingIOError:
            return True


class Session(dbus.service.Object):
    @dbus.service.signal("org.freedesktop.login1.Session", signature="")
    def Lock(self):
        pass


class Player(dbus.service.Object):
    paused = 0

    @dbus.service.method("org.mpris.MediaPlayer2.Player", in_signature="", out_signature="")
    def Pause(self):
        self.paused += 1


logind = Logind(bus, "/org/freedesktop/login1")
session = Session(bus, SESSION_PATH)
bus.request_name("org.freedesktop.login1")
player = Player(bus, "/org/mpris/MediaPlayer2")
bus.request_name("org.mpris.MediaPlayer2.fake.instance1")
loop = GLib.MainLoop()
failed = []


# in the main loop, which the bus objects belong to
def call(f):
    done = threading.Event()

    def run():
        f()
        done.set()
        return False

    GLib.idle_add(run)
    done.wait()


def expect(what, test, seconds=2.0):
    end = time.monotonic() + seconds
    while not test():
        if time.monotonic() > end:
            failed.append(what)
            print(f"  wrong: {what}")
            return
        time.sleep(0.02)


def content():
    try:
        with open(state) as f:
            return f.read()
    except FileNotFoundError:
        return None


def calls():
    try:
        with open(os.path.join(work, "calls")) as f:
            return f.read()
    except FileNotFoundError:
        return ""


def mark(path, there):
    if there:
        open(path, "w").close()
    elif os.path.exists(path):
        os.unlink(path)


def lock(is_locked):
    mark(lock_file, is_locked)


def block(what):
    logind.blocked = what
    call(lambda: logind.PropertiesChanged(MANAGER, {"BlockInhibited": what}, []))


# a client of its own connection
CLIENT = """
import dbus, sys
b = dbus.SessionBus()
s = dbus.Interface(b.get_object("org.freedesktop.ScreenSaver", sys.argv[1]), "org.freedesktop.ScreenSaver")
c = s.Inhibit("player", "video")
print(c, flush=True)
if sys.stdin.readline().strip() == "end":
    s.UnInhibit(c)
    print("ended", flush=True)
    sys.stdin.readline()
"""


def client(path):
    p = subprocess.Popen(
        [sys.executable, "-c", CLIENT, path], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True
    )
    p.stdout.readline()
    return p


def tests():
    process = subprocess.Popen([guard], stdout=subprocess.DEVNULL)
    try:
        expect("the delay is held at the start", logind.delaying, 5)
        expect("nothing inhibits at the start", lambda: content() == "")
        expect("the name is taken", lambda: bus.name_has_owner("org.freedesktop.ScreenSaver"))

        block("sleep:idle")
        expect("logind's idle inhibitor is seen", lambda: content() == "systemd-inhibit\n")
        block("sleep")
        expect("and its end", lambda: content() == "")

        for path in ("/org/freedesktop/ScreenSaver", "/ScreenSaver"):
            c = client(path)
            expect(f"an app inhibits ({path})", lambda: content() == "player: video\n")
            c.stdin.write("end\n")
            c.stdin.flush()
            expect("and stops", lambda: content() == "")
            c.kill()
        c = client("/ScreenSaver")
        expect("an app inhibits again", lambda: content() == "player: video\n")
        c.kill()
        expect("one that died no longer does", lambda: content() == "")

        call(session.Lock)
        expect("the Lock signal locks", lambda: calls().count("lock.sh\n") == 1)

        call(lambda: logind.PrepareForSleep(True))
        expect("what plays is paused before sleep", lambda: player.paused == 1)
        expect("it locks before sleep", lambda: calls().count("lock.sh\n") == 2)
        time.sleep(1)
        if not logind.delaying():
            failed.append("sleep waits for the lock")
            print("  wrong: sleep waits for the lock")
        lock(True)
        time.sleep(0.6)
        if not logind.delaying():
            failed.append("sleep waits for the lock screen to be drawn")
            print("  wrong: sleep waits for the lock screen to be drawn")
        mark(drawn_file, True)
        expect("sleep goes on once locked and drawn", lambda: not logind.delaying(), 1)
        call(lambda: logind.PrepareForSleep(False))
        if player.paused != 1:
            failed.append("nothing is paused after sleep")
            print("  wrong: nothing is paused after sleep")
        expect("the delay is back after sleep", logind.delaying)
        expect("and the screens", lambda: "hyprctl dispatch" in calls() and "dpms" in calls())
        expect("and the clocks are set right", lambda: "qs ipc call lock awake\n" in calls())

        mark(drawn_file, False)
        call(lambda: logind.PrepareForSleep(True))
        expect("a lock screen that's never drawn doesn't keep it awake", lambda: not logind.delaying(), 4)
        call(lambda: logind.PrepareForSleep(False))
        expect("the delay is back again", logind.delaying)

        lock(False)
        call(lambda: logind.PrepareForSleep(True))
        expect("a lock that never comes doesn't keep it awake", lambda: not logind.delaying(), 6)
    finally:
        process.kill()
        process.wait()
        loop.quit()


threading.Thread(target=tests).start()
loop.run()
sys.exit(1 if failed else 0)
