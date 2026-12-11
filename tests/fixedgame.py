# a game window of fixed size (min = max), app id / X11 class from argv[1]
import gi, sys
gi.require_version("Gtk", "3.0"); gi.require_version("Gdk", "3.0")
from gi.repository import GLib, Gdk, Gtk
GLib.set_prgname(sys.argv[1]); Gdk.set_program_class(sys.argv[1])
w = Gtk.Window(); w.set_default_size(640, 360); w.set_resizable(False); w.show_all(); Gtk.main()
