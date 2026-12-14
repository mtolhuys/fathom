# Changelog

## 0.3.7 (2026-12-14)

- Fathom speaks the language picked under Setup > Region > Language, from
  catalogs in `i18n/`, and now comes in Turkish. On an Omarchy before 4.5,
  which has no catalogs for plugins, it stays in English. By yeggis (#18).
- The filter folds the Turkish dotted and dotless i into a plain i, so "ısı"
  finds "ISI" and "inkscape" finds "Inkscape" on any keyboard.

## 0.3.6 (2026-11-15)

- `layout = "row"` in the `[fathom]` section of `shell.toml` lays the Deep out
  as a row: the selection in the middle, the windows you passed on its left
  and older ones on its right, each step smaller and fainter, with the
  sounding line lying flat between the cards and the map. Off by default.
  By raffsmagic (#17).

## 0.3.5 (2026-11-13)

- A last-seen frame takes at most 640 by 640 pixels. Its width was held to
  640, but its height followed the window, so a very tall window asked the
  shell for a very large image. Found in the review of the 0.3.4 update.

## 0.3.4 (2026-11-12)

- Cards can take their windows' shapes. Three keys under `[fathom]` in
  `shell.toml`, all optional, and without them nothing changes:
  `card-fit = "window"` draws each card closely around its window instead of
  in the monitor's shape, so a narrow column of a scrolling layout gets a
  narrow card; `card-padding` sets the space around the preview; and
  `card-background = false` keeps the card's surface behind the header only.
  Asked for by tyvsmith (#16).
- A last-seen frame can no longer come back after its window closed. A frame
  is read back a moment after it is asked for; one that arrived after the
  window had closed, or after another window had taken its address, was
  still kept. Each one is now tied to the window it was taken of.

## 0.3.3 (2026-11-11)

- Switching does less work. The cards are kept between openings and
  reused instead of being built again for every switch, cards outside the
  stack stop recomputing their place while the camera moves, and the map
  and the cards share one pass over Hyprland's window geometry. By
  yurikilian (#15).

## 0.3.2 (2026-11-08)

- The window you switch to comes to the top, also when it floats. Focusing a
  floating window left it behind the others, as on Omarchy's floating
  workspaces; Fathom now raises it right after the focus, the way Omarchy's
  dock does. Reported by wrnlb666 (#14).

## 0.3.1 (2026-11-05)

- A Hyprland config reload in the middle of a switch no longer leaves
  every other shortcut dead. The reload keeps Hyprland's submap but starts
  a fresh Lua state, so nothing was left to end Fathom's submap; the
  snippet now leaves it when it loads, also when Fathom is disabled.
  Reported by lester2pastm (#12).
- `open-on-single = true` in the `[fathom]` section of `shell.toml` makes the
  Alt chord open the field even when there is only one window, instead of
  doing nothing. Off by default. By yurikilian (#13). Ending a switch on
  that one window leaves the pointer where it is.

## 0.3.0 (2026-10-01)

- Your Omarchy wallpaper sits behind the field, under the theme's veil
  (a little thinner than before, still held to the same contrast floors),
  and a new wallpaper shows the next time the field opens. It loads only
  while the field is shown, so a quick `Alt`+`Tab` decodes nothing, and
  fades in once it is ready. By WhoIsCalebBrown (#8).
- Corners and borders follow Omarchy's appearance: the corner radius is
  Hyprland's `decoration:rounding` (square on a default Omarchy), and idle
  borders take the shell's `[controls]` border width. A `[fathom]` section
  in `~/.config/omarchy/shell.toml` (`corner-radius`, `border-width`)
  overrides both for Fathom alone and updates live. The radius sets the
  front card's corner and the rest keeps Fathom's proportions to it; the
  selection stays heavier than the idle border at any width. By caniswim
  (#7).
- `show-scratchpads = false` in the same `[fathom]` section leaves
  scratchpads out of the Deep, live; the map still shows them, and Alt+Tab
  passes over a hidden one. By CJKaufman (#5).
- `omarchy-shell fathom state` says whether the hold-mode watchdog is
  running (`watchdog`), so a switch stuck in hold mode, or one that runs
  unwatched, shows from the shell. By nixfred (#3).
- Letting go of `Alt` follows every XKB option that moves `Alt` or takes it
  off a key, 26 of them, among them `compose:ralt`, `grp:toggle` and
  `lv3:lalt_switch`, and any two together come out as XKB has them,
  whatever order they are written in. `altwin:ctrl_alt_win` puts `Alt` on
  the Windows keys, not on Ctrl as Fathom had it. The Lua tests check every
  option and every pair against xkbcli. By nixfred (#4).
- Installing takes two steps, and the README says so right under the
  command: `--enable` loads the overlay but leaves `Alt`+`Tab` where it was
  until Fathom's block is in `bindings.lua`. Another switcher (altswitch,
  Woogy7's Workspace Switcher) can stay, with Fathom's block after it, and
  has `Alt`+`Tab` back once Fathom is disabled or removed. Troubleshooting
  starts with this case, and `load-bindings --check` says what is missing
  when Fathom is enabled but does not hold `Alt`+`Tab`. Reported by
  mightywomble (#6).

## 0.2.2 (2026-09-26)

- Window titles, app names, workspace names and the filter render as plain
  text, like every other label in the overlay: markup in a title (an image
  from a web address, say) shows as typed and loads nothing. Asked for in the
  marketplace review. `tests/static.test.sh` fails on any Text without
  `textFormat: Text.PlainText`.
- The icon lookup never turns a window's app id or class into a file path:
  the window chooses those, so a class like `/etc/passwd` gets the lettered
  tile, and only a desktop entry's own `Icon` may name a file.

## 0.2.1 (2026-09-25)

- The `Alt` release also follows `kb_options` set per keyboard (`hl.device`),
  which the global setting does not show: the key held as the chord fires is
  the one whose release commits, whatever that keyboard's options say. Found
  and fixed by nixfred (#1).
- A sideways fling crosses as many workspaces as it is worth, the way a dive
  of several windows already did, and a chord always arms the watchdog when it
  switches to hold mode, also over a filter that matches nothing. By nixfred
  (#2).
- Main stays frozen while a marketplace submission is open:
  `bin/submission-guard`, installed as the pre-push hook, refuses a push to
  main while a submission or an update request for the listed plugin is open
  (`FATHOM_PUSH_DURING_REVIEW=1` lets a fix the review asks for through), and
  `bash bin/revalidate` then renders the submission's issue body
  again by omakit's retry edit protocol and, with `--edit`, watches until the
  marketplace has validated the new commit.

## 0.2.0 (2026-09-24)

Phase 1: the product.

- Every window is a card of the monitor's shape with its icon, title and age;
  the stack steps back evenly so every window stays readable. Age shows as fog
  (the brief's `depth * 0.08`), no longer as shrinking and fading.
- A map of every workspace, scratchpads included: a minimap per workspace with
  its windows at their real positions and app icons, what is on screen, the
  focused and urgent windows, and what a scrolling layout parks beside the
  screen.
- Arrows (up and down dive, left and right change workspace), Home, End,
  PageUp, PageDown, digits for a workspace, type to filter, Space to keep the
  field open, the wheel and the touchpad; clicks on cards, the caption and the
  map.
- The bindings hold a `fathom` submap while Alt is down, so the user's own Alt
  chords do not swallow Fathom's keys, and can be loaded twice. The overlay's
  background is blurred.
- A quick Alt+Tab no longer draws the overlay; the focus request goes out as
  soon as Hyprland gives focus back; windows that close mid-switch leave the
  field; ages seeded at startup read "earlier"; text follows Omarchy's text
  size.
- The sounding line: a depth gauge in fathoms beside the stack, a dot per
  window, the sounding lead at the selection; click or drag it to pick a
  window by time. The light fades as you dive; the caption reads the depth.
- Windows Hyprland cannot render (parked beside the screen by a scrolling
  layout) show the last frame Fathom saw of them, kept in memory only, or say
  they are off screen.
- Light themes: every color is derived from the theme's foreground,
  background, accent and urgent (`src/Palette.js`) and follows a theme switch
  live. A light theme gets paper cards above a pale veil, a white light from
  the surface and a haze instead of dark fog. Text tiers are mixed from the
  theme's own text and background and held to contrast floors in all 22
  Omarchy themes, also over a busy desktop; a theme's `muted` (pale on light
  themes, nearly the background on some dark ones) is no longer used for
  text, and an accent too faint to read is deepened. The veil is denser, so a
  bright page behind a dark theme (or a dark game behind a light one) no
  longer shows through the text.
- The map shows the last frame seen of each window, reusing the cards'
  snapshots (no capture of its own), and titles where the tiles have room. The
  window you were on keeps a frame too.
- App icons load only while shown, decoded at a few fixed sizes so a moving
  card never reloads its icon. Map tiles fade from icon to frame when the
  first frame is kept, and only a tile with a frame pays for a rounded clip.
- Other people's keyboards and setups: the `Alt` release follows XKB options
  that move `Alt` (to the Windows or Ctrl keys) and ignores an `AltGr`; it
  works without the submap too; and the overlay closing for any reason always
  leaves the submap, so no shortcut can be left held. The snippet binds
  nothing while Fathom is not enabled, returns whether it took `Alt`+`Tab`
  (for a fallback switcher), and cannot stop the rest of a config from
  loading. The README covers installing from GitHub, updating, removing, a
  `hyprland.conf`, and troubleshooting, and states the real minimums.
- The artwork (marketplace preview, README banner, demo) is rendered from the
  plugin's own QML by `bin/make-art`.
- `bin/dev-sync` stamps each install with the working tree's identity and
  waits for exactly that build to answer; `bin/dev-status` (read-only) says
  whether the running Fathom is the working tree.
- `tests/qml/render.sh` renders the field offscreen for design review, in
  dark and light themes, over a stand-in desktop.
- Never crash the compositor: the snippet loads once per Lua state and keeps
  no Hyprland object; `bin/load-bindings` is the one way to load it into a
  running Hyprland (checks before and after, stops if Hyprland's PID
  changed), and `bin/dev-sync` uses it so a changed snippet always takes
  effect. See docs/HYPRLAND-0.56.2-LUA-RELOAD-CRASH.md.

## 0.1.0 (not released)

Phase 0.

- Overlay on Alt+Tab with live thumbnails of every window on every regular
  workspace, on the focused monitor.
- Depth from focus recency, applied to scale and opacity; recency from the
  Hyprland socket2 stream, seeded from Hyprland's client list through
  Quickshell; the plugin starts no program.
- Tab and Shift+Tab move the camera, Alt release focuses, Escape cancels.
- IPC for state, field, captures, a frame-time bench and its statistics.
