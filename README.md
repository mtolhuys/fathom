<p align="center">
  <img src="docs/media/banner.webp" alt="Fathom: Alt+Tab that dives through time. An Omarchy plugin." width="100%">
</p>

# Fathom

A depth-based Alt+Tab for [Omarchy](https://omarchy.org/) Quattro.

Windows are placed on a z-axis by how long ago you last used them. The window
you used most recently is in front; older ones recede into the distance and
the fog. Hold `Alt`, dive with `Tab`, the arrows or the wheel, release `Alt` to
focus the window in front. Below the stack, a map shows every workspace with
its windows where they really are.

<p align="center">
  <img src="docs/media/demo.webp" alt="Alt+Tab opens Fathom over the desktop; Tab dives four windows deep while the sounding line's lead descends and the map follows; Right jumps to the next workspace; typing filters to a photo library; releasing Alt focuses it." width="100%">
</p>

Fathom is an overlay only: it never moves, resizes or closes a window. Focusing
the one you pick is the only thing it asks the compositor to do. It starts no
program, writes no file, and captures windows only while it is open.

## What you see

- **The Deep.** The window you are about to switch to is a large live card in
  front. Every window behind it is a card too, stepping back up and to the
  right, each with its app icon, title and how long ago you used it. Older
  windows sink into the fog.
- **The map.** A card per workspace (scratchpads included) with a minimap of
  its windows at their real positions, each showing the last frame Fathom saw
  of it (else its app icon) and its title where there is room. You see which
  workspace is on screen, which window is focused, which one wants your
  attention, and what a scrolling layout has parked beside the screen.
- **The sounding line.** A depth gauge beside the stack, marked in fathoms from
  "now" at the surface to two hours down. Every window is a dot at its depth,
  and the sounding lead hangs at the one you are on, descending as you dive;
  the light fades with it. Click or drag along the line to pick a window by
  how long ago you used it.
- **The caption.** The selection's title, app, workspace, age and depth.
- **Your wallpaper.** The current Omarchy wallpaper sits behind the field,
  under a themed veil that keeps the cards and labels readable. It refreshes
  the next time you open Fathom after changing your wallpaper.
- **Your theme, light or dark.** Every color comes from the Omarchy theme and
  follows it live. On a light theme the cards are paper above a pale veil;
  on a dark one, glass in the dark. Text is held to a readable contrast in
  every theme Omarchy ships.

<p align="center">
  <img src="docs/media/themes.webp" alt="Fathom in four Omarchy themes: Tokyo Night, Rosé Pine, Catppuccin Latte and Gruvbox" width="100%">
</p>

A window your scrolling layout parks beside the screen cannot be captured
(Hyprland does not render it). Fathom shows the last frame it saw of that
window, marked "last seen", or says it is off screen. Those frames stay in
memory only, and the map reuses them: it captures nothing of its own.

## Keys

Hold `Alt` while you use these; release `Alt` to focus the selection.

| Keys | Action |
| --- | --- |
| `Alt`+`Tab` | Open on the window you used before this one |
| `Tab` / `Shift`+`Tab` | One window deeper / shallower (wraps) |
| `↓` / `↑`, wheel | One window deeper / shallower |
| `→` / `←`, sideways wheel | The most recent window of the next / previous workspace |
| `1` to `9` | The most recent window on that workspace |
| `Home` / `End`, `PageDown` / `PageUp` | Front / back, five windows |
| Type letters | Filter by app, title or workspace (`Space` between words) |
| `Space` | Keep the field open after you release `Alt` |
| Click or drag on the sounding line | The window at that depth |
| `Enter`, a click on a window or the caption | Focus it |
| `Escape` | Clear the filter, or close without focusing |
| Click on empty space | Close without focusing |

A quick `Alt`+`Tab` switches back without drawing the overlay at all.

While you hold `Alt` after `Alt`+`Tab`, Fathom's bindings put Hyprland in a
`fathom` submap, so your own `Alt` shortcuts (Omarchy's `Alt`+`←` text
navigation, another switcher's `Alt`+`↑`) do not get in the way. They are back
the moment you release `Alt`.

Depth follows `log2(1 + seconds since focus / 30)`, clamped to 8: a window you
left 30 seconds ago is one unit deep, two minutes ago about 2.3, an hour ago
about 7. Right after the shell starts, Fathom knows the order of your windows
but not when you used them; those say "earlier" until you switch.

## Requirements

- Omarchy 4.0 or newer (Quattro: the Quickshell shell and its plugin system),
  with Quickshell 0.3 and Qt 6.9 or newer
- Hyprland 0.56 or newer, configured in Lua (Omarchy's default)

With a `hyprland.conf` instead of Lua, bind `Alt`+`Tab` and `Alt`+`Shift`+`Tab`
to the global shortcuts `fathom:next` and `fathom:previous` (for example
`bind = ALT, TAB, global, fathom:next`). The overlay commits when it sees `Alt`
released; a switch too quick for it to take the keyboard stays open until
`Enter` or `Escape`. The Lua snippet below does all of that for you.

## Install

1. Install the plugin and enable it:

   ```bash
   omarchy plugin add https://github.com/mtolhuys/fathom --enable
   ```

   `--enable` loads the overlay but leaves `Alt`+`Tab` where it was until
   step 2.

2. Give `Alt`+`Tab` to Fathom. Add this block at the end of
   `~/.config/hypr/bindings.lua`:

   ```lua
   -- fathom: begin
   do
     local fathom = os.getenv("HOME") .. "/.config/omarchy/plugins/io.github.mtolhuys.fathom/hypr/fathom.lua"
     local file = io.open(fathom, "r")
     if file then
       file:close()
       pcall(dofile, fathom)
     end
   end
   -- fathom: end
   ```

   Hyprland reloads its config when you save the file, and `Alt`+`Tab` opens
   Fathom. The block does nothing while Fathom is not installed or not enabled
   (the snippet checks the shell's `shell.json`), and an error in it can never
   stop the rest of your config from loading.

Check who owns `Alt`+`Tab` at any time:

```bash
bash ~/.config/omarchy/plugins/io.github.mtolhuys.fathom/bin/load-bindings --check
```

The block only loads Fathom's snippet, `hypr/fathom.lua`, so you need no
`unbind` of your own: the snippet unbinds `Alt`+`Tab` and
`Alt`+`Shift`+`Tab` (every binding Omarchy's defaults put on them) and then
binds its own. It does this only while Fathom is enabled, so with Fathom
disabled or removed nothing is unbound and Omarchy's `Alt`+`Tab` is back at
the next config reload. The snippet also adds a key hook that reports the
`Alt` release (following XKB options that move `Alt`, such as
`altwin:swap_alt_win`, and ignoring an `AltGr`), and frosts the background
behind the overlay.

Another switcher that binds `Alt`+`Tab`, such as altswitch or Woogy7's
Workspace Switcher (`io.github.woogy7.workspaces`), can keep its lines in
`bindings.lua`: Fathom's block goes last, after them, and takes `Alt`+`Tab`
over. Once Fathom is disabled or removed, the snippet binds nothing, and the
other switcher has `Alt`+`Tab` back at the next config reload. Or load the
other switcher from Fathom's block, only when Fathom does not take `Alt`+`Tab`:

<details>
<summary>The block with a fallback switcher</summary>

```lua
-- fathom: begin. Alt+Tab is Fathom's; altswitch is the fallback.
do
  local plugins = os.getenv("HOME") .. "/.config/omarchy/plugins/"
  local function exists(path)
    local file = io.open(path, "r")
    if file then file:close() end
    return file ~= nil
  end
  local fathom = plugins .. "io.github.mtolhuys.fathom/hypr/fathom.lua"
  local fallback = plugins .. "io.github.pablo-merino.altswitch/altswitch.lua"
  local ok, holds = false, false
  if exists(fathom) then
    ok, holds = pcall(dofile, fathom)
  end
  if not (ok and holds) and exists(fallback) then
    dofile(fallback)
  end
end
-- fathom: end.
```

</details>

Without the snippet, any binding can drive Fathom over IPC:
`omarchy-shell fathom hold 1` behaves like `Alt`+`Tab`,
`omarchy-shell fathom release` like releasing `Alt`, and
`omarchy-shell fathom open` opens the overview to browse with the keyboard.

## IPC

```bash
omarchy-shell fathom open       # open for browsing (Enter or click to focus)
omarchy-shell fathom state      # build identity, open state, watchdog, counts, filter
omarchy-shell fathom field      # every window with app, workspace, age, depth, fog
omarchy-shell fathom bench 10   # dive through the field for 10 s with the frame probe on
omarchy-shell fathom stats      # frame times of the last bench
omarchy-shell fathom captures   # which cards capture and which received a frame
```

The full list is in [docs/SPEC.md](docs/SPEC.md#ipc).

## Settings

Corners follow Omarchy's `Style.cornerRadius` (Hyprland's
`decoration:rounding`). Omarchy's default is square (`rounding = 0`), so
Fathom is square by default; the screenshots here show a rounded theme. The
radius is the front card's corner, and the rest keeps its proportions to it:
deeper cards round less as they shrink, the preview takes 0.55 of its card's
corner, the workspace cards take the radius as it is, and smaller parts
(tiles, badges, the filter bar) take it up to what their own size allows.

Idle borders follow the shell's `Style.normalBorderWidth`
(`normal-border-width` under `[controls]` in `shell.toml`, 1 by default). The
selection keeps Fathom's own heavier widths, always at least a pixel over the
idle border: the accent ring just outside the card, the workspace card
holding it and its tile. An urgent window's outline is never lighter than
the idle border.

To change Fathom alone, add a section to `~/.config/omarchy/shell.toml`:

```toml
[fathom]
corner-radius = 0
border-width = 2
show-scratchpads = false
open-on-single = true
card-fit = "window"
card-padding = 0
card-background = false
layout = "row"
```

| Key | Default | Description |
| :--- | :--- | :--- |
| `corner-radius` | Hyprland's rounding | The front card's corner, in pixels. |
| `border-width` | the shell's `[controls]` border width | Idle borders, in pixels. |
| `show-scratchpads` | `true` | When `false`, windows on special workspaces (scratchpads) drop out of the visible depth stack while staying visible on the workspace map. |
| `open-on-single` | `false` | When `true`, the Alt chord opens the field even with a single window instead of doing nothing. |
| `card-fit` | `"screen"` | When `"window"`, each card takes its window's own shape instead of the monitor's, so a narrow window (a column of a scrolling layout) gets a narrow card. |
| `card-padding` | follows the screen's size | The space between the card's edge and its preview, in pixels on the front card. |
| `card-background` | `true` | When `false`, only the header strip keeps the card's surface and the preview stands free. |
| `layout` | `"stack"` | When `"row"`, the selection sits in the middle with the windows you passed on its left and older ones on its right, and the sounding line lies flat between the cards and the map. |

The sizes are nonnegative pixels; zero is supported. Omit a key to follow
the shell again: `corner-radius` falls back to Hyprland's rounding,
`border-width` to the shell's `[controls]` border width (not Hyprland's
`border_size`). Empty, negative or nonnumeric values fall back the same way.
Only `false` (in any case) hides scratchpads; any other value keeps them.
Only `true` (in any case) turns `open-on-single` on; any other value leaves
it off.
Only `window` (in any case) fits cards to their windows, and only `false`
takes the surface from behind the preview. A fitted card keeps the top-right
corner the stack steps by, the header (icon, title, age) and the selection's
ring; `card-padding` shrinks with depth like the card and falls back to
Fathom's own when it is empty, negative or nonnumeric.
Only `row` (in any case) lays the Deep out as a row; any other value keeps
the stack.
Omarchy watches this user file and layers it over the current theme, so these
preferences update live, even while the overlay is open, and survive theme
changes and plugin updates. Themes may also provide the same `[fathom]`
section in their own `shell.toml`.
Fathom consumes the shell's existing values; it starts no process and writes
no files. Circular status markers and application icons (the lettered
tile for an app without one too) keep their shapes.

## Languages

Fathom speaks the language picked under Setup > Region > Language, on Omarchy
4.5 or newer: English and Turkish (by yeggis) so far. An older Omarchy keeps it
in English. Another language is one file: copy `i18n/en.json` to
`i18n/<code>.json` (Omarchy's language code, `pt-BR` for example) and
translate the values; a string the file leaves out stays English. Entries that
count (`"one"`, `"other"`, ...) take the plural forms of that language.

## Update

```bash
omarchy plugin update io.github.mtolhuys.fathom
```

A change to the bindings takes effect at the next config reload: save
`~/.config/hypr/bindings.lua`, or run `hyprctl reload`.

## Remove

```bash
omarchy plugin remove io.github.mtolhuys.fathom
```

Then delete the `fathom: begin` to `fathom: end` block from
`~/.config/hypr/bindings.lua` (put back your previous switcher's line if you
had one). Hyprland reloads on save and `Alt`+`Tab` is Omarchy's again.

## Troubleshooting

- **`Alt`+`Tab` is still the old switcher after `omarchy plugin add
  --enable`.** Enabling loads the overlay only: `Alt`+`Tab` becomes Fathom's
  with the block from step 2 of [Install](#install), at the end of
  `~/.config/hypr/bindings.lua`, after any other switcher's lines.
  `load-bindings --check` (above) says who owns `Alt`+`Tab` and what is
  missing.
- **`Alt`+`Tab` does nothing after `omarchy plugin disable`.** The bindings
  follow the shell's plugin list at each config reload: save
  `~/.config/hypr/bindings.lua` (or run `hyprctl reload`) and `Alt`+`Tab` is
  Omarchy's again. Enabling works the same way.
- **The overlay does not open.** `omarchy-shell fathom state` should answer;
  if it does not, the plugin is not loaded (`omarchy plugin list`).
  `load-bindings --check` (above) says who owns `Alt`+`Tab`.
- **Your `Alt` is on another key.** Fathom reads `input:kb_options` at each
  switch, and the key held as `Alt`+`Tab` fires commits too, whatever that
  keyboard's own options say; tell us about a remap it misses.

## Development

```bash
bash bin/test              # manifest, logic, Lua bindings, offscreen QML tests,
                           # qmllint, ShellCheck, `omarchy plugin validate`
bash tests/qml/render.sh   # render the field offscreen into screenshots-local/
bash bin/make-art          # the preview, the banner and the demo, from the QML
bash bin/dev-sync          # install the working tree, stamped with its identity
bash bin/dev-status        # is the running Fathom the working tree? (read-only)
bash bin/revalidate        # point an open marketplace submission at the current main
bash bin/load-bindings     # the only way to write to the running Hyprland (--check, --fresh)
```

`bin/dev-sync` runs the tests, installs the working tree through `omarchy
plugin add`, enables it and waits until exactly this build answers on IPC.
When the installed snippet changed it reloads Hyprland's config through
`bin/load-bindings`. Never load the snippet with a raw `hyprctl eval`:
`bin/load-bindings` refuses an unsafe snippet, loads it at most once per
Hyprland Lua state, and checks that Hyprland is still the same process
afterwards (see
[docs/HYPRLAND-0.56.2-LUA-RELOAD-CRASH.md](docs/HYPRLAND-0.56.2-LUA-RELOAD-CRASH.md)).

The offscreen QML tests and renders need the Qt 6 `qmltestrunner` (package
`qt6-declarative`). They run the real controller and view against stub
Quickshell modules in `tests/qml/stubs`.

Fathom follows the [omakit](https://github.com/mtolhuys/omakit) workflow. On a
committed change:

```bash
omakit inspect .                                   # what the tree does, file and line
omakit verify .                                    # the marketplace's own security baseline
omakit submit . --category <c> --tags <a,b> --offline
omakit weigh io.github.mtolhuys.fathom             # restarts the shell; asks first
```

Fathom starts no program and keeps no file of its own, so it carries neither
of omakit's blocks; `DEVELOPMENT.md` says what happens if that ever changes.

## What it weighs

Weighs nothing measurable: no CPU above the floor (0.07%) and no child process, on Omarchy 4.0.0.alpha, measured with omakit weigh on 2026-09-24

Measured with `omakit weigh io.github.mtolhuys.fathom` (three runs) in
omakit's disposable Omarchy 4.0.4 guest, whose shell reports its version as
4.0.0.alpha. Memory is not claimed: the shell's own startup variance is larger
than any difference Fathom makes. 0.2.0 weighed the same there.

## Known limitations

- Windows opened while the field is open join the next switch.
- A scrolling layout's windows parked beside the screen cannot be captured
  live (Hyprland does not render them); they show their last seen frame, or
  their app icon until Fathom has seen them.
- The recency map starts over when the shell restarts (Fathom writes no
  files); it is seeded from Hyprland's focus order.
- Mouse parallax is not built yet.

## License

[MIT](LICENSE)
