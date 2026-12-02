# Nautilus follows the theme as it changes. GTK reads ~/.config/gtk-4.0/gtk.css once, as an app starts; this reads it
# too, over that, and again each time it's another file (config/theme/apps/gtk.py links it to the palette's). Loaded
# by nautilus-python.

import os

import gi

gi.require_version("Gtk", "4.0")
from gi.repository import Gdk, Gio, GLib, GObject, Gtk, Nautilus

CSS = os.path.expanduser("~/.config/gtk-4.0/gtk.css")


class LiveTheme(GObject.GObject, Nautilus.InfoProvider):
    """Nothing about files: nautilus-python only keeps a module that has a provider."""

    def update_file_info(self, file):
        return Nautilus.OperationResult.COMPLETE


def start():
    display = Gdk.Display.get_default()
    if display is None:
        return False
    provider = Gtk.CssProvider()
    Gtk.StyleContext.add_provider_for_display(display, provider, Gtk.STYLE_PROVIDER_PRIORITY_USER + 1)

    def load(*_):
        if os.path.exists(CSS):
            provider.load_from_path(CSS)

    global monitor              # watches as long as it's kept
    monitor = Gio.File.new_for_path(CSS).monitor_file(Gio.FileMonitorFlags.WATCH_MOVES, None)
    monitor.connect("changed", load)
    load()
    return False


GLib.idle_add(start)
