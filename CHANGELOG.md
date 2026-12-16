# Changelog

## Unreleased

### Added

- 3D on XR glasses: in SBS mode (3840x1080) a fullscreen window is drawn twice
  as wide, so half SBS films fill both eyes; Mod+Shift+D (`wm:sbs`) shows full
  SBS films at native width and is remembered in `$XDG_STATE_HOME/gluewc/sbs`.
- Deband on XR glasses: dark gradients are smoothed and dithered before
  they reach the micro-OLED, while exact colours stay exact; Mod+Shift+B
  (`wm:deband`) toggles it and is remembered in `$XDG_STATE_HOME/gluewc/deband`.
- `tools/viture-3d`: switch VITURE glasses between 2D and 3D from a key
  instead of holding their button.
- An output whose pinned `mode` size is no longer offered falls back to its
  preferred mode instead of a custom mode it cannot show.
- `xr_driver = <command>` runs the XR head tracker only while the band is up
  and stops its process group when the band goes off, the glasses are
  unplugged or gluewc quits.
- Mod+Shift+X turns the XR band on or off on every output and the choice is
  remembered in `$XDG_STATE_HOME/gluewc/xr`.
- Hyprland IPC `dispatch wm:<action>` runs any gluewc bind action, so a panel
  can toggle the XR band with `dispatch wm:xr`.
- `output = NAME rgb=auto|full|limited` sets the connector's Broadcast RGB.
  `full` stops the 16-235 squeeze the kernel applies to TV timings, which put
  steps in the shadows of XR glasses at 1080p60/120.
- `GLUEWC_CONFIG` picks the config file, for sessions that keep their own.
- Hyprland IPC `killwindow <selector>`: kills the window's process, for apps
  that ignore a close request.
- Closing a laptop's lid while another screen is on turns the built-in panel
  off and moves its windows to the other screen; opening it turns the panel
  back on. Unplugging the last other screen with the lid shut does the same.
- `handheld = true`: every new window opens on a workspace of its own, the
  first empty one, and that workspace is shown. Dialogs stay over their parent.
  Super belongs to the console's Home button there: the built-in Super binds
  and the Super tap that opens the overview are off (binds the config adds
  after the `handheld` line stay), and the remote's Home key never reaches apps.
- Touchscreens: touches go to the window under the finger, while the overview
  and windows without touch support get a left mouse button from the first
  finger. Four fingers leave the application and act like a four-finger
  touchpad swipe: sideways changes workspace, up and down open and close the
  overview. The screen is the one the device names, otherwise the built-in panel
- `install.sh --with-bar` now leaves a bar that starts: Quickshell comes from
  the distribution where it is packaged (Artix has it in `galaxy`, CachyOS in
  `extra`) and is built from source into the prefix everywhere else (Chimera,
  Alpine, openSUSE), with CLI11 fetched when the distribution has none and the
  crash handler left out so cpptrace is not needed. The bar's helpers come
  along (`curl`, `bluez`, `upower`), the Bluetooth daemon is enabled on OpenRC,
  runit, dinit, s6 and systemd, `--dry-run` shows the bar's packages, and the
  version check no longer flags the noctalia-qs fork. `--update` rebuilds a
  Quickshell built here when Qt moved under it
- Chimera Linux: recognised as its own family (clang, musl, `gmake`, dinit,
  `doas`), with wlroots 0.20 from its repositories and SceneFX, gluewc and
  Quickshell built on top. `foot` and `wmenu` stand in for alacritty and rofi,
  which Chimera does not package, and a config seeded by the installer is
  pointed at them
- The installer installs a terminal and a launcher (alacritty and rofi) with
  the compositor, since the compiled defaults open them and a session without
  them is an empty screen; `doas` and `run0` work where there is no `sudo`
- NixOS and finix: `programs.gluewc.bar.enable` installs `glueqs` (the QML tree
  packaged from this flake's `glueqs` input, run by the Quickshell in nixpkgs),
  the tools its panels use, Bluetooth and UPower, and seeds new accounts with
  `autostart = glueqs`. `packages.glueqs` and `packages.gluewc-with-bar` are
  exposed too
- Monitors are configured from the config file and applied live: `output =
  NAME mode=... pos=... scale=... transform=... enabled=... mirror=...`, with
  `*` for every output without a line of its own. Mirroring shows a monitor's
  whole screen on another one, scaled to fit with black bars, without a
  second scene: the mirror sits on the same spot of the layout at its own
  scale, has no workspaces or windows, and closes its own bar while it copies.
  `output = * mirror=eDP-1` is the one-line "same picture everywhere". The
  current state of every output, modes included, is written to
  `$XDG_STATE_HOME/gluewc/outputs` and printed by `gluewc-msg outputs`
- `gluewc-backlight up|down`, now behind the brightness keys: 5% steps down to
  10%, then 1% steps to 0, so the backlight can go all the way off and does
  not jump in the dark. It wraps `brightnessctl` or `light` and keeps stepping
  on panels whose levels are coarser than 1%
- Nothing crosses a monitor edge any more. Every window is cut at the edge of
  its own monitor — a scroll-layout column hanging off the right, a window
  sliding a full screen away during a workspace switch, a retile crossing the
  edge for a few frames, a drift canvas that runs past it — and so is every
  overview card, panel and shadow. With two monitors the neighbour used to
  show the other monitor's off-screen columns and, in the overview, its side
  panels sliding in from the wrong side
- The overview is live: the windows keep getting frame callbacks while it is
  up and every commit redraws the card it belongs to, so a video plays inside
  its card and a terminal keeps scrolling. A wallpaper that changes while the
  overview is open changes in the cards too
- Every keybinding with a modifier works inside the overview — open a
  terminal, close a window, cycle layouts — and the cards follow; the bindings
  that would switch workspace underneath it move the overview instead. The
  scroll layout's overview arrows no longer drop presses during a transition
  and the card pans smoothly with the strip
- `start_in_overview = true` opens the session straight onto the overview
- `wm:move_left/right/up/down`, on `Super+Ctrl+Arrow` by default: the window
  trades places with its neighbour in that direction, and when there is none
  left it goes on to the workspace that lies that way (up/down in the scroll
  layout, left/right elsewhere). `wm:move_to_workspace_*` stay for the second
  half on its own
- `gluewc-msg`, a dwl-ipc client (`status`, `workspace N`, `move N`, `layout
  NAME`, `quit`, `-o OUTPUT`), and `$XDG_STATE_HOME/gluewc/workspaces`, one
  line per output with the active workspace and the window counts, written on
  every change. Together they give a bar without a dwl-ipc module — upstream
  quickshell, a script — the workspaces; glueqs uses them now, so it no longer
  needs the `Quickshell.DWL` module that only the noctalia-qs fork carries
- `gluewc-session` uses the user D-Bus bus that systemd or dbus-broker already
  runs instead of starting a second one with `dbus-run-session` (which split
  the desktop in two on Arch: portals and PipeWire on one bus, the apps on the
  other), starts audio through the systemd user units where there are any
  instead of next to them, and elsewhere starts PipeWire, WirePlumber and
  pipewire-pulse in order and restarts one that dies, with their output in
  `~/.local/state/gluewc-audio.log`. `dbus-update-activation-environment` is
  called with `--systemd` so bus-activated services under systemd see the
  display too
- `install.sh` installs `xdg-desktop-portal` and `xdg-desktop-portal-wlr`
  with the session (screen sharing and file dialogs for Discord, Flatpaks and
  Electron apps), writes a WirePlumber drop-in that keeps Bluetooth headphones
  on their music profile when an app opens the microphone (the classic
  "Discord broke my sound"), installs `curl` and `bluez` with the bar, warns
  about a Quickshell older than 0.2 and about a wallpaper daemon left in the
  autostart now that glueqs paints the wallpaper itself
- The compositor logs the Wayland socket it runs on

- `install.sh --update` pulls the checkout it runs from, hands over to the
  script that came with the new source, rebuilds and installs. Re-running the
  installer already worked from `curl | sh`, which clones fresh every time, but
  from an existing checkout it rebuilt the same old source because nothing
  pulled
- Every install and update now ends by listing the settings and bindings the
  shipped defaults have that your own `config.conf` does not, so new
  keybindings surface instead of sitting unnoticed in a file the installer
  must not rewrite. Settings match by name and bindings by key combination, so
  one deliberately pointed elsewhere is not reported missing; `autostart` is
  left out. `--check-config` prints the list on its own
- `install.sh --with-bar` sets up glueqs, the quickshell bar written for
  gluewc: the package where the distribution has one, a clone or pull of the
  bar into `~/.config/quickshell/glueqs`, and a single `autostart = qs -c
  glueqs` line. quickshell is missing from Alpine and older Fedora, Debian and
  Ubuntu, so that step is allowed to fail — the bar is configured either way
  and the script says where to get the binary

- `wm:move_to_workspace_left/right/up/down` take the focused window along to
  the workspace in that direction, on the same axis `Super+Arrow` steps along
  when there is nothing left to focus: left and right in the BSP and drift
  layouts, up and down in the scroll layout, which stacks workspaces
  vertically the way niri does. A press across that axis does nothing
- `Super+Ctrl+wheel` takes the window along to the workspace the wheel lands
  on, the mouse counterpart of `Super+Ctrl+Arrow`. Plain `Super+wheel` still
  only changes the view
- Screenshots without reaching for a script: `Print` saves the screen and
  `Shift+Print` saves an area drawn with the mouse, both into
  `$XDG_PICTURES_DIR/Screenshots`; `Ctrl+Print` and `Super+Shift+S` put the
  same two onto the clipboard. Cancelling the selection with Escape takes no
  picture
- The installer brings in what the default bindings call: `grim` and `slurp`
  for screenshots, `wl-clipboard`, `playerctl` for the media keys and
  `brightnessctl` (`dev-libs/light` on Gentoo, which is the fallback the
  bindings already had) for the backlight. Those keys used to be bound to
  helpers nothing installed


- finix is recognised as its own family. It reports `ID=nixos` so that the
  NixOS tooling it reuses keeps working, so it is matched on the name in
  `/etc/os-release` ahead of the nixos branch, and it gets its own flake
  instructions pointing at `/etc/finix` and `finix-rebuild`
- The NixOS module runs on finix. finix has no systemd and spells several
  options differently — `programs.pipewire`, `services.rtkit` and
  `services.polkit` against NixOS's `services.pipewire`, `security.rtkit` and
  `security.polkit` — and has no display-manager session registry at all. The
  module now sets only the options the running system declares, so one import
  works on both
- The installer knows many more derivatives by name: Parabola, BlackArch,
  SteamOS, RebornOS and Obarun; MX, antiX, Deepin, Trisquel, KDE neon, PureOS,
  Parrot, SparkyLinux, Peppermint and TUXEDO OS; Ultramarine, Bazzite, Bluefin
  and Oracle Linux; SLED, SLES and GeckoLinux; Funtoo, Calculate, Redcore and
  Pentoo


- Media, volume and backlight on the function row: Mod-F1 plays and pauses,
  Mod-F2 and Mod-F3 step through tracks, Mod-Shift-F2 and Mod-Shift-F3 seek,
  Mod-F4 to Mod-F6 mute and change the volume, Mod-Shift-F4 mutes the
  microphone, and Mod-F7 and Mod-F8 drive the backlight — so a keyboard
  without media keys, or with them behind Fn, can still reach all of it.
  Normal mode has the same keys without Mod
- The volume and backlight commands pick the helper that is installed instead
  of insisting on one: `wpctl`, which ships with WirePlumber, before `pactl`,
  and `brightnessctl` before `light`
- Saving the config applies it: `~/.config/gluewc/config.conf` is watched and
  reloaded on the spot, including when an editor writes a temporary file and
  renames it over the original
- A line the config parser rejects is reported rather than only logged: a red
  strip across the top of the screen, a `notify-send` notification naming the
  line, and a log entry with its number. Everything that did parse still
  applies, so a typo cannot leave the session without keybinds
- NixOS support through a flake: a package, an overlay, a `nix develop` shell
  and a `programs.gluewc` NixOS module that registers the session with the
  display manager and sets up PipeWire, the portals and Xwayland
- The installer sets up sound as well: PipeWire, WirePlumber and the ALSA and
  PulseAudio bridges are installed with the build dependencies and their user
  units are enabled on systemd distributions, with `--no-audio` to opt out
- The installer recognises more distributions by name — Artix, CachyOS, Garuda,
  ArcoLinux, Devuan, Mint, Pop!_OS, elementary, Zorin, Kali, Raspberry Pi OS,
  Nobara, Rocky, AlmaLinux, postmarketOS — and an unlisted distribution now
  falls back to whichever package manager is on PATH instead of being rejected
- A detailed git-and-make build walkthrough in the installation guide, covering
  `PREFIX`, `DESTDIR`, `config.h`, private wlroots builds and staying up to date

### Changed

- The drift camera pan moved from `Super+Ctrl+Arrow` to `Super+Alt+Arrow` to
  make room for the workspace move. In the BSP and scroll layouts that
  binding still swaps windows, which `Super+Shift+Arrow` already did
- gluewc now builds against wlroots 0.20 and SceneFX 0.5. The two move
  together: SceneFX 0.5 requires wlroots 0.20, and neither is compatible with
  the 0.19/0.4 pair gluewc used before
- Rounded corners now go through the SceneFX 0.5 corner API: the corner
  location enum was replaced by a four-value `fx_corner_radii`, so each corner
  carries its own radius. The rendered result is unchanged
- The backdrop blur behind a window is now a scene node of its own instead of a
  flag on the surface buffer, masked by that buffer so it stays inside the
  parts the client actually paints — the same effect the old
  `ignore_transparent` flag gave. Window clones in the overview and in the
  close animation get a matching blur node, so previews keep their effects
- The installer follows: it installs `wlroots0.20` where a distribution has it
  (Arch, Alpine, Void) and builds wlroots 0.20.2 from source everywhere else.
  No distribution packages SceneFX 0.5 yet, so that one is always built from
  source


- Mod-F1 to Mod-F3 replace the bare F1 to F3 media binds in insert mode, which
  gives applications their function keys back
- `gluewc-session` looks for its default config next to its own prefix, and
  honours `GLUEWC_DATADIR`, so a custom `--prefix` and a Nix store path seed
  `~/.config/gluewc/config.conf` like a distribution install does
- BSP direct manipulation: Mod-drag no longer tears a tiled window out into a
  float, it hands the window the tile it is dropped on and the two trade
  places in the tree; Mod-right-drag moves the splits the window sits between
  instead of floating it, grabbing the edges nearest the click so a corner
  drag resizes in both directions at once. Windows that are already floating
  are still moved and resized as floats and stay floating.

### Fixed

- Only one window is reported active to taskbars and docks: focus coming back
  from a layer surface (a launcher, a home screen) to another window left the
  window before it marked active too.
- A keybinding that spawns a program which is not installed no longer dumps
  core. The forked child still shares the compositor's wlroots and GL state, so
  reporting the failure through `die()` ran the exit handlers over that state,
  crashed, and the crash handler wrote a 40 MB core file — for nothing worse
  than a missing terminal. The child now prints the same message and leaves
  through `_exit()`. Both fork sites had it: the keybinding and the `-s`
  startup command

- The flake builds. It never had, and nobody had tried it: `strictDeps` puts a
  nativeBuildInput's pkg-config files on `PKG_CONFIG_PATH_FOR_BUILD` and the
  wrapper on `PATH` replaces `PKG_CONFIG_PATH` with the host list alone, so
  asking pkg-config where wayland-scanner lives returned nothing and make ran
  `enum-header` as a command. The scanner is on `PATH` already, so a makeFlag
  names it
- `flake.lock` is committed. Without it `nix run github:vladbiber/gluewc` could
  not start at all: an unlocked input has to be locked before evaluation, and a
  flake fetched from GitHub lives in the read-only store
- The flake instructions no longer read like installation steps. `nix run`
  builds the compositor and then runs it — it takes over the screen and does
  not return, which looked like an install that had hung — and the trial
  command now names a terminal and a launcher, without which the compositor
  comes up correctly and shows a black screen with no way to open anything

- `make` finds the wlroots and SceneFX the installer builds. They land under
  `PREFIX`, which is not on pkg-config's default search path on most
  distributions, so a plain `make` — and `sudo make install`, which drops the
  environment — failed with "Package 'wlroots-0.20' was not found" until
  `PKG_CONFIG_PATH` was set by hand. `config.mk` now adds
  `$PREFIX/lib/pkgconfig` and `$PREFIX/lib64/pkgconfig` itself, behind
  whatever `PKG_CONFIG_PATH` already holds

- The Alpine package list asked for `ninja` and `seatd-dev`, neither of which
  exists there; the names are `ninja-build` and `libseat-dev`
- The Gentoo package list asked for `gui-libs/scenefx`, which is not in
  `::gentoo` but in an overlay, and left out `media-libs/libdisplay-info`,
  `dev-libs/libliftoff` and `sys-apps/hwdata`
- An unknown distribution with no recognised package manager no longer stops
  the installer: it warns, builds the libraries from source and lets the
  version checks name whatever is still missing


- Clicks landed in the wrong place in the drift layout at any zoom other than
  1:1, and the error grew with the zoom until parts of a window stopped
  responding at all. wlroots hit-tests a scaled buffer in destination pixels
  and hands the result to the client as surface coordinates, which only agree
  while nothing is scaled; the camera zoom is now divided back out before the
  point is compared against the input region and passed on
- A window that left the canvas kept its zoomed buffers, and with them the
  wrong hit test, until it next committed
- The drift clip was a border width too large, so a window's own content was
  drawn over its right and bottom border
- A drift window whose client never acknowledged a resize held the canvas at a
  size the client was not painting at for as long as it lived; the pending
  resize now expires like the frame it holds up
- A drift window that takes its real size after mapping, which is the first
  thing a browser does, is resized around its middle, so it keeps the place it
  was given instead of walking out of it

## 0.2.0 — 2026-08-15

### Added

- Window open and close animations that scale the frame: a window grows out
  of its own centre when it appears and collapses back into it when it goes,
  with the whole frame — surface, border and rounded corners — scaled per
  frame instead of only sliding into place
- `animation_type_open` and `animation_type_close` (`zoom`, `slide`, `fade`,
  `none`), separate `animation_duration_open` and `animation_duration_close`,
  `zoom_initial_ratio` and `zoom_end_ratio`, and CSS-style cubic-bezier easing
  through `animation_curve_open` and `animation_curve_close`
- Niri-style scrolling layout as a second per-monitor layout: windows form
  columns on an endless horizontal strip that scrolls to follow focus, and new
  windows open in their own column beside the focused one
- Column consume/expel with Mod-Comma / Mod-Period (`wm:consume`, `wm:expel`)
- Column width resize and maximize through the existing ratio/split actions
- Vertical workspace slide and a vertical, wallpaper-backed overview while the
  scrolling layout is active
- Scroll layout direct manipulation: Mod-drag reorders the strip in place,
  Mod-right-drag resizes the column; focus moves exit fullscreen like niri
- niri-style gestures in the scroll layout: three-finger vertical swipes change
  workspace, horizontal swipes walk the windows; overview arrows pan the strip
  on the x axis while Up/Down change workspace
- Focus ring on the focused window inside the overview (hidden when window
  decorations are toggled off)
- Scroll layout Mod-F is maximize-column instead of fullscreen: the column
  grows to the full screen width and a second press restores the previous
  width; real fullscreen remains on Mod-Shift-F
- driftwm-style drift layout as a third per-monitor layout; Mod-N now cycles
  BSP, the scroll layout and drift. Windows keep their native size on an
  infinite canvas, each workspace has its own camera and new windows are
  placed in free space and panned into view
- Drift camera zoom that scales the live surfaces instead of resizing the
  clients: Mod-plus/minus/0, Mod+scroll at the pointer, a two- or three-finger
  pinch, and Mod-W to fit every window of the workspace on screen
- Drift camera panning with Mod-Ctrl-arrow, three-finger swipes and scrolling
  over bare canvas
- Drift direct manipulation: Mod-drag or Alt-drag moves a window with edge
  snapping and auto-pan at the viewport edges, Alt-Shift-drag moves the whole
  snapped cluster, Mod-right-drag resizes, Mod-Shift-arrow nudges
- Mod-Shift-drag pans the drift camera by dragging the canvas itself, so a
  plain mouse can move around a canvas that windows cover; the wheel only
  pans over bare canvas and the three-finger swipe needs a touchpad
- The active layout is remembered between sessions in
  `$XDG_STATE_HOME/gluewc/layout` (`remember_layout` turns it off)
- Four-finger gestures for workspaces and the overview in every layout, plus a
  four-finger pinch for the overview
- `layout`, `drift_snap`, `drift_nudge`, `drift_zoom_min`, `drift_zoom_max`,
  `drift_zoom_step` and `drift_pan_speed` runtime settings, and the
  `wm:layout:*`, `wm:pan_*`, `wm:zoom_*` actions
- The dwl IPC layout name now reports the active layout, and bars can select
  one through `set_layout`

### Changed

- The layout cycle moved from Mod-M to Mod-N, and Mod-M now quits the session
  alongside Mod-Shift-Q
- Mod-wheel changes workspace in every layout, including drift; the drift
  camera zoom moved to Mod-Shift-wheel
- Two-finger scrolling no longer changes workspace in the overview; the
  overview is walked with three fingers, the wheel or the keyboard
- The overview focus ring is drawn only in the scroll layout

### Fixed

- A closing overview that never reached its last frame left the screen without
  a single window on it: the tiling layers stay switched off until the
  transition ends, and only then does anything turn them back on, so the
  session looked empty, nothing under the pointer could be focused and every
  key was swallowed. The close now has a deadline and completes by hand if the
  frames stop coming
- A client that never acknowledges a resize no longer freezes its output
  indefinitely; after 300 ms it is drawn at whatever size it has, instead of
  holding back every frame and leaving an animation stuck halfway
- A workspace hide animation that finished after the workspace came back hid a
  window that belonged to the current workspace, leaving it invisible and
  unfocusable; animations left over from an earlier switch are also settled
  before a new one starts
- Moving the pointer now hands the keyboard to the window under it whenever
  nothing holds keyboard focus at all: focus dropped while the cursor stayed
  on a window used to be unrecoverable without moving the pointer off it and
  back, because the window was already the pointer focus
- Three-finger gestures now also work when the touchpad reports them as a
  pinch, instead of doing nothing or zooming the drift camera by accident
- The overview no longer draws clones at the wrong scale while the drift
  camera is zoomed: the zoom is kept applied on the live buffers the overview
  clones from, so the focus ring stopped showing as a band beside or inside
  the selected window
- Moving a drift window to another workspace or monitor while the camera was
  zoomed shrank it by the zoom factor, because the canvas size was taken from
  the on-screen box

## 0.1.0 — 2026-08-15

Initial gluewc release.

### Added

- Automatic BSP tiling with nine workspaces per output
- Directional focus, swapping and modal keyboard control
- Runtime appearance, XKB, autostart and keybind configuration
- In-place config reload
- GNOME-style animated overview with neighboring workspaces
- Mouse overview navigation and window drag between workspaces
- Two- and three-finger touchpad gestures
- Animated window open, close, retile and workspace transitions
- SceneFX rounded corners, blur and optional transparency
- Layer-shell launcher animation, including Rofi
- XWayland, session-lock and output power-management support
- dwl IPC and foreign-toplevel integration for bars and shells
- Display-manager session wrapper and multi-distribution installer

### Based on

gluewc started from dwl 0.8. The repository retains the upstream Git history
and the complete license notices.
