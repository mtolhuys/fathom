// Offscreen tests for the real Fathom controller, field view, planes, frame
// probe and recency tracker, against stub Quickshell modules (tests/qml/stubs).
// tests/qml/run.sh copies src/ next to this file with FieldSurface.qml swapped
// for the plain-item host, then runs qmltestrunner.

import QtQuick
import QtTest
import FathomTest
import Quickshell
import Quickshell.Hyprland
import qs.Commons as Commons
import "../src"
import "../src/Depth.js" as Depth
import "../src/Layout.js" as Layout

TestCase {
  id: testCase

  name: "Fathom"
  when: windowShown
  // TestCase is invisible by default, and invisible items get no pointer
  // events.
  visible: true
  width: 800
  height: 600

  Component {
    id: fathomComponent

    Fathom {}
  }

  function toplevel(address, workspaceId, history, options) {
    const extra = options || {}
    return {
      address: address,
      title: "Window " + address,
      workspace: { id: workspaceId, name: String(workspaceId) },
      wayland: extra.noHandle ? null : {
        appId: "foot",
        contentReady: extra.contentReady !== false,
        width: extra.size ? extra.size[0] : 1600,
        height: extra.size ? extra.size[1] : 1000
      },
      lastIpcObject: {
        mapped: extra.mapped !== false,
        focusHistoryID: history,
        size: extra.size || [1600, 1000],
        grouped: extra.grouped || []
      }
    }
  }

  // Three windows, a1 focused now, b2 before it, c3 before that. Workspace 1
  // is on screen, workspace 2 is not.
  function setUpDesktop(list) {
    FakeSystem.reset()
    const values = list || [toplevel("a1", 1, 0), toplevel("b2", 1, 1), toplevel("c3", 2, 2)]
    Hyprland.usingLua = true
    Hyprland.toplevels = { values: values }
    Hyprland.activeToplevel = values[0]
    Hyprland.focusedWorkspace = { id: 1 }
    Hyprland.focusedMonitor = { name: "eDP-1" }
    Hyprland.monitors = { values: [{ name: "eDP-1", activeWorkspace: { id: 1 } }] }
    Hyprland.dispatches = []
    Hyprland.refreshCount = 0
  }

  function createFathom() {
    const fathom = createTemporaryObject(fathomComponent, testCase)
    verify(fathom !== null, "Fathom instantiates")
    const ipc = FakeSystem.ipc("fathom")
    verify(ipc !== null, "registers the fathom IPC target")
    tryVerify(function() { return JSON.parse(ipc.state()).seeded === true }, 2000, "seeds from the toplevels' focusHistoryID")
    return fathom
  }

  // What a switch to the window sends: the focus, then the raise (#14).
  function switchedTo(key) {
    return [
      'hl.dsp.focus({ window = "address:0x' + key + '" })',
      'hl.dsp.window.alter_zorder({ mode = "top", window = "address:0x' + key + '" })'
    ]
  }

  function lastDispatches() {
    return Hyprland.dispatches
  }

  function init() {
    Commons.Color.shellValues = ({})
    Quickshell.environment = ({})
    Commons.Style.cornerRadius = 7
    Commons.Style.normalBorderWidth = 1
    setUpDesktop()
  }

  function namedChildren(item, name, found) {
    const list = found || []
    if (item.objectName === name) list.push(item)
    for (let i = 0; i < item.children.length; i++) namedChildren(item.children[i], name, list)
    return list
  }

  // The front card and the workspace cards take the corner radius as it is;
  // what sits inside them, and the controls, follow it within their own size.
  function verifyAppearance(fathom, radius, borderWidth) {
    const view = fathom.fieldView
    const plane = view.planeAt(fathom.selectedIndex)
    verify(plane !== null)
    compare(plane.depthScale, 1)
    compare(plane.radius, radius)
    compare(findChild(plane, "cardSurface").border.width, borderWidth)
    // The selection ring sits outside the card, heavier than the idle border.
    const outline = findChild(plane, "selectionOutline")
    compare(outline.anchors.margins, -3 * plane.unit)
    compare(outline.radius, radius > 0 ? radius + 3 * plane.unit : 0)
    compare(outline.border.width, Math.max(borderWidth + 1, 2.5 * plane.unit))
    compare(findChild(plane, "previewFrame").radius, radius * 0.55)
    const surfaces = namedChildren(view.map, "workspaceSurface")
    verify(surfaces.length === 2)
    for (let i = 0; i < surfaces.length; i++) {
      compare(surfaces[i].radius, radius)
      compare(surfaces[i].border.width, surfaces[i].parent.holdsSelection ? Math.max(borderWidth + 1, 1.5) : borderWidth)
    }
    const tile = findChild(view.map.tileFor(fathom.selectedIndex), "tileOutline")
    verify(tile.width > 0)
    compare(tile.radius, Math.min(radius, tile.width / 4))
    compare(tile.border.width, Math.max(borderWidth + 1, 2 * view.unit))
    const idleTile = findChild(view.map.tileFor(fathom.selectedIndex === 0 ? 1 : 0), "tileOutline")
    compare(idleTile.border.width, borderWidth)
    const filterBar = findChild(view, "filterBar")
    verify(filterBar.height > 0)
    compare(filterBar.radius, Math.min(radius, filterBar.height / 2))
    compare(filterBar.border.width, borderWidth)
  }

  function test_appearance_follows_shell_tokens_live() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    verifyAppearance(fathom, 7, 1)
    Commons.Style.cornerRadius = 0
    Commons.Style.normalBorderWidth = 2
    verifyAppearance(fathom, 0, 2)
    Commons.Style.cornerRadius = 12
    verifyAppearance(fathom, 12, 2)
  }

  function test_appearance_user_overrides_update_live_and_allow_zero() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    Commons.Color.shellValues = ({ "fathom.corner-radius": "0", "fathom.border-width": "2" })
    verifyAppearance(fathom, 0, 2)
    Commons.Style.cornerRadius = 20
    Commons.Style.normalBorderWidth = 3
    verifyAppearance(fathom, 0, 2)
    Commons.Color.shellValues = ({ "fathom.corner-radius": "4", "fathom.border-width": "0" })
    verifyAppearance(fathom, 4, 0)
    Commons.Color.shellValues = ({})
    verifyAppearance(fathom, 20, 3)
  }

  function test_appearance_receded_cards_have_smaller_corners() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    const view = fathom.fieldView
    const front = view.planeAt(fathom.selectedIndex)
    let behind = null
    for (let i = 0; i < view.planeCount; i++) {
      const plane = view.planeAt(i)
      if (plane.inField && plane.r > 0 && (behind === null || plane.r < behind.r)) behind = plane
    }
    verify(behind !== null, "a card sits behind the selection")
    verify(behind.depthScale < 1)
    for (const token of [4, 12]) {
      Commons.Style.cornerRadius = token
      compare(front.radius, token)
      verify(behind.radius > 0 && behind.radius < front.radius,
        "the receded card's corner (" + behind.radius + ") is smaller than the front card's (" + front.radius + ")")
      compare(behind.radius, token * behind.depthScale)
    }
    Commons.Style.cornerRadius = 0
    compare(front.radius, 0)
    compare(behind.radius, 0)
  }

  function test_appearance_selection_ring_follows_the_card_corner() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    const plane = fathom.fieldView.planeAt(fathom.selectedIndex)
    verify(plane.selected)
    const ring = findChild(plane, "selectionOutline")
    Commons.Style.cornerRadius = 0
    compare(plane.radius, 0)
    compare(ring.anchors.margins, -3 * plane.unit)
    compare(ring.radius, 0)
    Commons.Style.cornerRadius = 12
    verify(plane.radius > 0)
    compare(ring.radius, plane.radius + 3 * plane.unit)
  }

  function test_appearance_selection_stays_heavier_than_the_idle_border() {
    const urgent = toplevel("c3", 2, 2)
    urgent.urgent = true
    setUpDesktop([toplevel("a1", 1, 0), toplevel("b2", 1, 1), urgent])
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    const view = fathom.fieldView
    const plane = view.planeAt(fathom.selectedIndex)
    const ring = findChild(plane, "selectionOutline")
    const idle = findChild(plane, "cardSurface")
    const urgentPlane = view.planeAt(2)
    verify(urgentPlane.urgent && !urgentPlane.selected)
    const urgentOutline = findChild(urgentPlane, "selectionOutline")
    const surfaces = namedChildren(view.map, "workspaceSurface")
    const holding = surfaces.filter(surface => surface.parent.holdsSelection)
    const other = surfaces.filter(surface => !surface.parent.holdsSelection)
    verify(holding.length === 1 && other.length === 1)
    const tile = findChild(view.map.tileFor(fathom.selectedIndex), "tileOutline")
    const idleTile = findChild(view.map.tileFor(fathom.selectedIndex === 0 ? 1 : 0), "tileOutline")
    for (const width of [1, 3]) {
      Commons.Style.normalBorderWidth = width
      compare(idle.border.width, width)
      verify(ring.border.width > idle.border.width,
        "the selection ring (" + ring.border.width + ") is wider than the idle border (" + width + ")")
      compare(urgentOutline.anchors.margins, 0)
      compare(urgentOutline.border.width, Math.max(width, 1.5))
      verify(urgentOutline.border.width >= idle.border.width)
      compare(other[0].border.width, width)
      verify(holding[0].border.width > other[0].border.width)
      compare(idleTile.border.width, width)
      verify(tile.border.width > idleTile.border.width)
    }
  }

  // Only "false" hides scratchpads, in any case and with spaces around it;
  // anything else, or no value, keeps them.
  function test_appearance_show_scratchpads_hides_only_on_false() {
    const fathom = createFathom()
    const appearance = fathom.fieldView.appearance
    verify(appearance.showScratchpads)
    const cases = [["false", false], ["FALSE", false], [" false ", false], ["no", true], ["", true]]
    for (let i = 0; i < cases.length; i++) {
      Commons.Color.shellValues = ({ "fathom.show-scratchpads": cases[i][0] })
      compare(appearance.showScratchpads, cases[i][1], JSON.stringify(cases[i][0]))
      compare(fathom.showScratchpads, cases[i][1], JSON.stringify(cases[i][0]))
    }
  }

  // Off unless the value is "true", in any case and with spaces around it.
  function test_appearance_open_on_single_is_opt_in() {
    const fathom = createFathom()
    const appearance = fathom.fieldView.appearance
    verify(!appearance.openOnSingle)
    const cases = [["true", true], ["TRUE", true], [" true ", true], ["false", false], ["yes", false], ["", false]]
    for (let i = 0; i < cases.length; i++) {
      Commons.Color.shellValues = ({ "fathom.open-on-single": cases[i][0] })
      compare(appearance.openOnSingle, cases[i][1], JSON.stringify(cases[i][0]))
      compare(fathom.openOnSingle, cases[i][1], JSON.stringify(cases[i][0]))
    }
  }

  // #16. Without a value every card keeps the monitor's shape, whatever its
  // window's; "window" (in any case) draws the card closely around the
  // window, on the top-right corner the stack steps by.
  function test_appearance_card_fit_follows_the_window_only_on_window() {
    setUpDesktop([toplevel("a1", 1, 0, { size: [640, 1000] }), toplevel("b2", 1, 1), toplevel("c3", 2, 2)])
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    fathom.select(0)
    const view = fathom.fieldView
    const plane = view.planeAt(0)
    tryVerify(function() { return plane.selected && Math.abs(plane.r) < 0.001 }, 2000)
    const stage = view.stage
    const right = stage.frontX + stage.frontWidth / 2
    const top = stage.frontY - stage.frontHeight / 2
    const cases = [["", false], ["screen", false], ["window", true], [" WINDOW ", true], ["true", false]]
    for (let i = 0; i < cases.length; i++) {
      Commons.Color.shellValues = ({ "fathom.card-fit": cases[i][0] })
      compare(view.appearance.cardFitsWindow, cases[i][1], JSON.stringify(cases[i][0]))
      fuzzyCompare(plane.x + plane.width, right, 0.01)
      fuzzyCompare(plane.y, top, 0.01)
      const frame = findChild(plane, "previewFrame")
      fuzzyCompare(frame.width / frame.height, 0.64, 0.01)
      if (!cases[i][1]) {
        fuzzyCompare(plane.width, stage.frontWidth, 0.01)
        fuzzyCompare(plane.height, stage.frontHeight, 0.01)
        continue
      }
      fuzzyCompare(plane.height, stage.frontHeight, 0.01)
      fuzzyCompare(plane.width, frame.width + plane.pad * 2, 0.01)
      verify(plane.width < stage.frontWidth / 2, "the card is as narrow as its window")
      // The selection's ring and the click area follow the card.
      const ring = findChild(plane, "selectionOutline")
      fuzzyCompare(ring.width, plane.width + 6 * plane.unit, 0.01)
    }
    // A window of the monitor's shape fills its box either way.
    Commons.Color.shellValues = ({ "fathom.card-fit": "window" })
    const full = view.planeAt(1)
    verify(full.inField && full.r > 0)
    const box = Layout.deepPlane(stage, full.r)
    verify(full.width <= box.width + 0.01 && full.height <= box.height + 0.01)
    fuzzyCompare(full.x + full.width, box.x + box.width / 2, 0.01)
  }

  // Pixels on the front card, zero included; shrinking with depth like the
  // card. No value, or an invalid one, keeps Fathom's own padding.
  function test_appearance_card_padding_replaces_fathoms_own() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    const view = fathom.fieldView
    const front = view.planeAt(fathom.selectedIndex)
    let behind = null
    for (let i = 0; i < view.planeCount; i++) {
      const plane = view.planeAt(i)
      if (plane.inField && plane.r > 0 && (behind === null || plane.r < behind.r)) behind = plane
    }
    verify(behind !== null)
    const own = Math.max(3, 8 * front.unit)
    compare(front.pad, own)
    const header = findChild(front, "cardHeader")
    compare(header.x, own + 2 * front.unit)
    for (const invalid of ["", "-1", "wide"]) {
      Commons.Color.shellValues = ({ "fathom.card-padding": invalid })
      compare(front.pad, own, JSON.stringify(invalid))
    }
    Commons.Color.shellValues = ({ "fathom.card-padding": "0" })
    compare(front.pad, 0)
    compare(behind.pad, 0)
    const frame = findChild(front, "previewFrame")
    fuzzyCompare(frame.parent.width, front.width, 0.01)
    // The header keeps its inset: the title never touches the card's edge.
    compare(header.x, own + 2 * front.unit)
    Commons.Color.shellValues = ({ "fathom.card-padding": "20" })
    compare(front.pad, 20)
    compare(behind.pad, 20 * behind.depthScale)
    compare(header.x, 20 + 2 * front.unit)
  }

  // Only "false" takes the surface from behind the preview; the header strip
  // keeps it, and the selection's ring stays around the whole card.
  function test_appearance_card_background_hides_only_on_false() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    const plane = fathom.fieldView.planeAt(fathom.selectedIndex)
    const surface = findChild(plane, "cardSurface")
    const ring = findChild(plane, "selectionOutline")
    const cases = [["", true], ["true", true], ["none", true], ["false", false], [" FALSE ", false]]
    for (let i = 0; i < cases.length; i++) {
      Commons.Color.shellValues = ({ "fathom.card-background": cases[i][0] })
      compare(fathom.fieldView.appearance.cardBackground, cases[i][1], JSON.stringify(cases[i][0]))
      compare(surface.width, plane.width)
      compare(surface.height, cases[i][1] ? plane.height : plane.headerHeight)
      compare(surface.bottomLeftRadius, cases[i][1] ? plane.radius : 0)
      compare(surface.topLeftRadius, Math.min(plane.radius, surface.height / 2))
      verify(ring.visible)
      compare(ring.height, plane.height + 6 * plane.unit)
    }
  }

  function test_appearance_invalid_overrides_fall_back() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    const invalid = ["", " ", "-2", "NaN", "Infinity", "none"]
    for (let i = 0; i < invalid.length; i++) {
      Commons.Color.shellValues = ({ "fathom.corner-radius": invalid[i], "fathom.border-width": invalid[i] })
      verifyAppearance(fathom, 7, 1)
    }
  }

  function test_seed_orders_field_front_to_back() {
    createFathom()
    const rows = JSON.parse(FakeSystem.ipc("fathom").field())
    compare(rows.length, 3)
    compare(rows[0].address, "0xa1")
    compare(rows[1].address, "0xb2")
    compare(rows[2].address, "0xc3")
    fuzzyCompare(rows[1].depth, 1, 0.01)
    fuzzyCompare(rows[2].depth, Math.log(3) / Math.LN2, 0.01)
    compare(rows[0].fog, 0)
    fuzzyCompare(rows[1].fog, Depth.fogForDepth(1), 0.01)
    compare(rows[0].age, "focused")
    compare(rows[1].age, "earlier", "a seeded age is not printed as measured")
    compare(rows[1].app, "Foot")
  }

  function test_seed_waits_for_the_client_list() {
    // Before Quickshell's j/clients reply lands, lastIpcObject is empty.
    const bare = [toplevel("a1", 1, 0), toplevel("b2", 1, 1)]
    for (let i = 0; i < bare.length; i++) bare[i].lastIpcObject = {}
    setUpDesktop(bare)
    const fathom = createTemporaryObject(fathomComponent, testCase)
    const ipc = FakeSystem.ipc("fathom")
    wait(100)
    compare(JSON.parse(ipc.state()).seeded, false)
    verify(Hyprland.refreshCount >= 1, "asks Quickshell to refresh the client list")
    Hyprland.toplevels = { values: [toplevel("a1", 1, 0), toplevel("b2", 1, 1)] }
    tryVerify(function() { return JSON.parse(ipc.state()).seeded === true }, 2000, "seeds once the data is there")
    const rows = JSON.parse(ipc.field())
    compare(rows[0].address, "0xa1")
    fuzzyCompare(rows[1].depth, 1, 0.01)
    verify(fathom !== null)
  }

  function test_alt_tab_opens_on_previous_window_and_release_focuses() {
    const fathom = createFathom()
    verify(FakeSystem.press("fathom", "next"))
    verify(fathom.opened)
    compare(fathom.mode, "hold")
    compare(fathom.selectedIndex, 1)
    FakeSystem.press("fathom", "next")
    compare(fathom.selectedIndex, 2)
    FakeSystem.press("fathom", "release")
    verify(!fathom.opened)
    tryCompare(Hyprland, "dispatches", switchedTo("c3"), 1000)
  }

  function test_wallpaper_loads_only_while_the_field_is_shown() {
    const fathom = createFathom()
    const view = fathom.fieldView
    view.wallpaperUrl = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVQI12P4z8AAAAMBAQAY3Y2wAAAAAElFTkSuQmCC"
    compare(String(view.wallpaperImage.source), "")
    FakeSystem.press("fathom", "next")
    verify(fathom.opened && !fathom.revealed)
    compare(String(view.wallpaperImage.source), "", "nothing loads before the field is shown")
    FakeSystem.press("fathom", "release")
    wait(150)
    compare(String(view.wallpaperImage.source), "", "a quick Alt+Tab loads nothing")
    FakeSystem.press("fathom", "next")
    tryCompare(view.wallpaperImage, "status", Image.Ready, 2000)
    tryCompare(view.wallpaperImage, "opacity", 1, 1000)
    FakeSystem.press("fathom", "release")
    compare(String(view.wallpaperImage.source), "", "and it goes when the field closes")
  }

  function test_wallpaper_path_is_a_file_url() {
    Quickshell.environment = ({ HOME: "/home/a b#1" })
    const fathom = createFathom()
    // A "#" in the path stays part of it instead of starting a fragment.
    compare(fathom.fieldView.wallpaperUrl, Qt.url("file:///home/a%20b%231/.local/state/omarchy/current/background"))
    Quickshell.environment = ({})
    compare(String(createFathom().fieldView.wallpaperUrl), "", "no HOME, no wallpaper")
  }

  function test_keys_step_and_alt_release_commits() {
    const fathom = createFathom()
    FakeSystem.press("fathom", "next")
    tryVerify(function() { return fathom.fieldView.activeFocus || testCase.Window.activeFocusItem !== null })
    wait(0)
    keyPress(Qt.Key_Tab)
    compare(fathom.selectedIndex, 2)
    keyPress(Qt.Key_Backtab)
    compare(fathom.selectedIndex, 1)
    keyPress(Qt.Key_Tab, Qt.ShiftModifier)
    compare(fathom.selectedIndex, 0)
    keyPress(Qt.Key_Tab)
    keyRelease(Qt.Key_Alt)
    verify(!fathom.opened)
    tryCompare(Hyprland, "dispatches", switchedTo("b2"), 1000)
  }

  function test_escape_closes_without_focusing() {
    const fathom = createFathom()
    FakeSystem.press("fathom", "next")
    wait(0)
    keyPress(Qt.Key_Escape)
    verify(!fathom.opened)
    wait(250)
    compare(Hyprland.dispatches.length, 0)
  }

  function test_release_twice_focuses_once() {
    const fathom = createFathom()
    FakeSystem.press("fathom", "next")
    wait(0)
    keyRelease(Qt.Key_Alt)
    FakeSystem.press("fathom", "release")
    wait(250)
    compare(Hyprland.dispatches, switchedTo("b2"))
  }

  function test_hold_needs_two_windows() {
    setUpDesktop([toplevel("a1", 1, 0)])
    const fathom = createFathom()
    FakeSystem.press("fathom", "next")
    verify(!fathom.opened)
    compare(FakeSystem.ipc("fathom").open(), "ok")
    verify(fathom.opened)
    compare(fathom.mode, "browse")
  }

  // `open-on-single` opens the field on one window: its card stands in front,
  // the watchdog runs, a second Tab stays on it and the release ends the switch.
  function test_open_on_single_holds_the_field_on_one_window() {
    setUpDesktop([toplevel("a1", 1, 0)])
    Commons.Color.shellValues = ({ "fathom.open-on-single": "true" })
    const fathom = createFathom()
    FakeSystem.press("fathom", "next")
    verify(fathom.opened)
    compare(fathom.mode, "hold")
    compare(fathom.selectedIndex, 0)
    verify(JSON.parse(FakeSystem.ipc("fathom").state()).watchdog)
    tryVerify(function() { return fathom.revealed }, 1000)
    verify(fathom.fieldView.planeAt(0).visible, "its one card is in front")
    FakeSystem.press("fathom", "next")
    compare(fathom.selectedIndex, 0)
    FakeSystem.press("fathom", "previous")
    compare(fathom.selectedIndex, 0)
    FakeSystem.press("fathom", "release")
    verify(!fathom.opened)
    wait(250)
    compare(Hyprland.dispatches, [], "no focus request, which would warp the pointer")
  }

  // From an empty workspace the one window is somewhere to go, even though
  // Quickshell still names it as the active toplevel there.
  function test_open_on_single_focuses_the_window_from_an_empty_workspace() {
    setUpDesktop([toplevel("a1", 1, 0)])
    Hyprland.focusedWorkspace = { id: 2 }
    Commons.Color.shellValues = ({ "fathom.open-on-single": "true" })
    const fathom = createFathom()
    FakeSystem.press("fathom", "next")
    verify(fathom.opened)
    FakeSystem.press("fathom", "release")
    verify(!fathom.opened)
    tryCompare(Hyprland, "dispatches", switchedTo("a1"), 1000)
  }

  // Nothing to show is still nothing to show, and the setting applies live.
  function test_open_on_single_still_needs_a_window_and_follows_the_setting() {
    setUpDesktop([toplevel("a1", 1, 0)])
    Commons.Color.shellValues = ({ "fathom.open-on-single": "true" })
    const fathom = createFathom()
    FakeSystem.press("fathom", "next")
    verify(fathom.opened)
    FakeSystem.press("fathom", "release")
    verify(!fathom.opened)

    Commons.Color.shellValues = ({})
    FakeSystem.press("fathom", "next")
    verify(!fathom.opened)

    Commons.Color.shellValues = ({ "fathom.open-on-single": "true" })
    Hyprland.toplevels = { values: [] }
    FakeSystem.press("fathom", "next")
    verify(!fathom.opened)
    compare(FakeSystem.ipc("fathom").hold(1), "no windows")
  }

  function test_browse_ignores_alt_release_and_enter_commits() {
    const fathom = createFathom()
    compare(FakeSystem.ipc("fathom").open(), "ok")
    compare(fathom.selectedIndex, 0)
    FakeSystem.press("fathom", "release")
    verify(fathom.opened)
    wait(0)
    keyPress(Qt.Key_Tab)
    keyPress(Qt.Key_Return)
    verify(!fathom.opened)
    tryCompare(Hyprland, "dispatches", switchedTo("b2"), 1000)
  }

  function test_chord_step_arms_browse_mode() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    FakeSystem.press("fathom", "next")
    compare(fathom.mode, "hold")
    compare(fathom.selectedIndex, 1)
    FakeSystem.press("fathom", "release")
    verify(!fathom.opened)
  }

  function test_chord_on_an_empty_filter_arms_the_watchdog() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    FakeSystem.ipc("fathom").filter("zzz")
    compare(fathom.order.length, 0)
    FakeSystem.press("fathom", "next")
    compare(fathom.mode, "hold")
    verify(findChild(fathom, "watchdog").running, "hold mode is never left without the watchdog")
    compare(JSON.parse(FakeSystem.ipc("fathom").state()).watchdog, true, "and the state says so")
    FakeSystem.ipc("fathom").pin()
    compare(JSON.parse(FakeSystem.ipc("fathom").state()).watchdog, false, "a pinned field runs no watchdog")
    fathom.cancel()
  }

  function test_shell_summon_with_step_behaves_like_the_chord() {
    const fathom = createFathom()
    fathom.open('{"step":-1}')
    verify(fathom.opened)
    compare(fathom.mode, "hold")
    compare(fathom.selectedIndex, 2)
    fathom.close()
    verify(!fathom.opened)
    fathom.open("not json")
    compare(fathom.mode, "browse")
    fathom.close()
    wait(250)
    compare(Hyprland.dispatches.length, 0)
  }

  function test_hyprlang_config_uses_focuswindow() {
    const fathom = createFathom()
    Hyprland.usingLua = false
    FakeSystem.press("fathom", "next")
    FakeSystem.press("fathom", "release")
    tryCompare(Hyprland, "dispatches", ["focuswindow address:0xb2", "alterzorder top,address:0xb2"], 1000)
  }

  function test_grouped_window_activates_its_tab_first() {
    setUpDesktop([toplevel("a1", 1, 0), toplevel("b2", 1, 1, { grouped: ["0xa9", "0xb2"] })])
    createFathom()
    FakeSystem.press("fathom", "next")
    FakeSystem.press("fathom", "release")
    tryCompare(Hyprland, "dispatches", [
      'hl.dsp.group.active({ window = "address:0xb2", index = 2 })'
    ].concat(switchedTo("b2")), 1000)
  }

  function test_focus_events_reorder_the_field() {
    const fathom = createFathom()
    Hyprland.rawEvent({ name: "activewindowv2", data: "c3" })
    Hyprland.rawEvent({ name: "activewindow", data: "foot,title" })
    Hyprland.rawEvent({ name: "activewindowv2", data: "" })
    const rows = JSON.parse(FakeSystem.ipc("fathom").field())
    compare(rows[0].address, "0xc3")
    compare(rows[1].address, "0xa1")
    verify(rows[1].seconds < 1, "the window that just lost focus is right behind the front")
    Hyprland.rawEvent({ name: "closewindow", data: "a1" })
    compare(JSON.parse(FakeSystem.ipc("fathom").state()).trackedWindows, 2)
  }

  function test_unusable_windows_are_left_out_and_scratchpads_kept() {
    const scratch = toplevel("b2", -98, 1)
    scratch.workspace = { id: -98, name: "special:term" }
    setUpDesktop([
      toplevel("a1", 1, 0),
      scratch,
      toplevel("c3", 1, 2, { mapped: false }),
      toplevel("d4", 1, 3, { noHandle: true }),
      toplevel("e5", 3, 4)
    ])
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    compare(fathom.field.length, 3)
    compare(fathom.field[1].address, "b2")
    compare(fathom.field[2].address, "e5")
    const labels = fathom.groups.map(group => group.label)
    compare(labels, ["1", "3", "term"])
  }

  function test_scratchpads_can_be_excluded_via_config() {
    const scratch = toplevel("b2", -98, 1)
    scratch.workspace = { id: -98, name: "special:term" }
    setUpDesktop([
      toplevel("a1", 1, 0),
      scratch,
      toplevel("e5", 3, 4)
    ])
    Commons.Color.shellValues = ({ "fathom.show-scratchpads": "false" })
    const fathom = createFathom()
    verify(!fathom.showScratchpads)
    FakeSystem.ipc("fathom").open()
    compare(fathom.field.length, 3, "field keeps all windows")
    compare(fathom.order.length, 2, "order excludes scratchpad")
    compare(fathom.field[fathom.order[0]].address, "a1")
    compare(fathom.field[fathom.order[1]].address, "e5")
    compare(fathom.groups.map(group => group.label), ["1", "3", "term"], "the map keeps the scratchpad")
  }

  // A hidden scratchpad never takes the selection: Alt+Tab passes over it to
  // the window behind it, and opening from a scratchpad starts at the most
  // recent window shown.
  function test_hidden_scratchpads_are_never_selected_on_open() {
    const scratch = toplevel("b2", -98, 1)
    scratch.workspace = { id: -98, name: "special:term" }
    setUpDesktop([toplevel("a1", 1, 0), scratch, toplevel("e5", 3, 4)])
    Commons.Color.shellValues = ({ "fathom.show-scratchpads": "false" })
    const fathom = createFathom()
    openHeld(fathom)
    compare(fathom.selectedEntry.address, "e5")
    // The header counts what the Deep holds, as the counter does.
    const summary = findChild(fathom.fieldView, "summary")
    verify(summary.visible)
    compare(summary.text, "2 windows  ·  2 workspaces")
    compare(findChild(fathom.fieldView, "counter").text, "2 / 2")
    keyRelease(Qt.Key_Alt)
    verify(!fathom.opened)
    tryCompare(Hyprland, "dispatches", switchedTo("e5"), 1000)

    const current = toplevel("b2", -98, 0)
    current.workspace = { id: -98, name: "special:term" }
    setUpDesktop([current, toplevel("a1", 1, 1), toplevel("e5", 3, 4)])
    const fromScratchpad = createFathom()
    FakeSystem.ipc("fathom").open()
    compare(fromScratchpad.selectedEntry.address, "a1")
  }

  // Changing the setting while the field is open takes effect at once; the
  // selection and the pin stay, and a hidden selection moves behind.
  function test_scratchpads_hide_and_return_while_open() {
    const scratch = toplevel("b2", -98, 1)
    scratch.workspace = { id: -98, name: "special:term" }
    setUpDesktop([toplevel("a1", 1, 0), scratch, toplevel("e5", 3, 4)])
    const fathom = createFathom()
    openHeld(fathom)
    keyPress(Qt.Key_Space, Qt.AltModifier)
    verify(fathom.pinned)
    keyPress(Qt.Key_Down)
    compare(fathom.selectedEntry.address, "e5")

    Commons.Color.shellValues = ({ "fathom.show-scratchpads": "false" })
    compare(Array.from(fathom.order), [0, 2])
    compare(fathom.slots[1], -1)
    compare(fathom.selectedEntry.address, "e5", "the selection stays")
    verify(fathom.pinned, "the pin stays")
    const summary = findChild(fathom.fieldView, "summary")
    const counter = findChild(fathom.fieldView, "counter")
    compare(summary.text, "2 windows  ·  2 workspaces")
    compare(counter.text, "2 / 2")

    Commons.Color.shellValues = ({})
    compare(Array.from(fathom.order), [0, 1, 2])
    compare(fathom.selectedEntry.address, "e5")
    verify(fathom.pinned)
    compare(summary.text, "3 windows  ·  3 workspaces")
    compare(counter.text, "3 / 3")

    keyPress(Qt.Key_Up)
    compare(fathom.selectedEntry.address, "b2")
    Commons.Color.shellValues = ({ "fathom.show-scratchpads": "FALSE" })
    compare(fathom.selectedEntry.address, "e5", "a hidden selection moves to the window behind it")
    verify(fathom.opened)
  }

  function test_cards_recede_and_the_camera_follows() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 3)
    const front = fathom.fieldView.planeAt(0)
    const middle = fathom.fieldView.planeAt(1)
    const back = fathom.fieldView.planeAt(2)
    const stage = fathom.fieldView.stage
    fuzzyCompare(front.width, stage.frontWidth, 1e-3)
    fuzzyCompare(front.opacity, 1, 1e-6)
    fuzzyCompare(middle.width, stage.frontWidth * Layout.SIZE_Q, 1e-3)
    verify(back.z < middle.z && middle.z < front.z, "front cards draw on top")
    verify(middle.x + middle.width > front.x + front.width && back.x + back.width > middle.x + middle.width,
      "every deeper card shows a band past the one in front")
    verify(middle.y < front.y && back.y < middle.y, "every deeper card shows its header above the one in front")
    verify(middle.fog > 0 && front.fog === 0, "cards behind the camera wear fog")

    // Diving to the middle window: it reaches the front, the front card flies past.
    FakeSystem.press("fathom", "next")
    tryVerify(function() { return Math.abs(middle.width - stage.frontWidth) < 1e-3 }, 1000)
    tryVerify(function() { return front.opacity < 1e-3 }, 1000)
    verify(!front.visible, "a passed card stops drawing")
    verify(middle.selected)
    compare(middle.fog, 0)
  }

  function test_click_on_a_plane_focuses_it() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 3)
    const back = fathom.fieldView.planeAt(2)
    tryVerify(function() { return back.width > 1 })
    // The sliver of the back plane that shows past the planes in front of it.
    mouseClick(back, back.width * 0.97, back.height / 2)
    tryVerify(function() { return !fathom.opened }, 1000)
    tryCompare(Hyprland, "dispatches", switchedTo("c3"), 1000)
  }

  function test_click_on_empty_space_cancels() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 3)
    mouseClick(fathom.fieldView, 10, fathom.fieldView.height - 10)
    verify(!fathom.opened)
    wait(250)
    compare(Hyprland.dispatches.length, 0)
  }

  function test_captures_report_off_screen_workspaces() {
    setUpDesktop([toplevel("a1", 1, 0), toplevel("b2", 2, 1, { contentReady: false })])
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 2)
    const rows = JSON.parse(FakeSystem.ipc("fathom").captures())
    compare(rows.length, 2)
    compare(rows[0].workspaceVisible, true)
    compare(rows[0].hasContent, true)
    compare(rows[0].sourceSize, "1600x1000")
    const front = fathom.fieldView.planeAt(0)
    compare(rows[0].card, Math.round(front.width) + "x" + Math.round(front.height))
    compare(rows[0].preview, Math.round(front.previewSize.width) + "x" + Math.round(front.previewSize.height))
    compare(rows[1].workspaceVisible, false)
    compare(rows[1].hasContent, false)
    verify(fathom.firstContentMs >= 0, "records time to first frame")
  }

  function test_bench_measures_frames_and_closes() {
    const fathom = createFathom()
    compare(FakeSystem.ipc("fathom").bench(2), "ok")
    verify(fathom.opened)
    verify(fathom.fieldView.probe.running)
    tryVerify(function() { return !fathom.opened }, 4000, "bench closes the field")
    const stats = JSON.parse(FakeSystem.ipc("fathom").stats())
    compare(stats.windows, 3)
    verify(stats.frames !== null)
    verify(stats.frames.frames > 10, "collected frame intervals: " + JSON.stringify(stats.frames))
    compare(JSON.parse(FakeSystem.ipc("fathom").captures()).length, 3)
    compare(Hyprland.dispatches.length, 0)
  }

  function test_probe_is_off_during_normal_use() {
    const fathom = createFathom()
    FakeSystem.press("fathom", "next")
    verify(!fathom.fieldView.probe.running)
  }

  function test_ipc_state_reports_build_identity() {
    createFathom()
    const state = JSON.parse(FakeSystem.ipc("fathom").state())
    compare(state.buildIdentity, "0.3.7-deep")
    compare(state.opened, false)
    compare(state.usingLua, true)
    compare(state.trackedWindows, 3)
  }

  // ------------------------------------------------------------ 0.2 input

  function openHeld(fathom) {
    FakeSystem.press("fathom", "next")
    tryVerify(function() { return fathom.fieldView.activeFocus || testCase.Window.activeFocusItem !== null })
    wait(0)
  }

  function test_arrows_dive_and_stop_at_the_ends() {
    const fathom = createFathom()
    openHeld(fathom)
    compare(fathom.selectedIndex, 1)
    keyPress(Qt.Key_Down)
    compare(fathom.selectedIndex, 2)
    keyPress(Qt.Key_Down)
    compare(fathom.selectedIndex, 2, "arrows stop at the far end")
    keyPress(Qt.Key_Up, Qt.AltModifier)
    compare(fathom.selectedIndex, 1, "with Alt held too")
    keyPress(Qt.Key_Home)
    compare(fathom.selectedIndex, 0)
    keyPress(Qt.Key_Up)
    compare(fathom.selectedIndex, 0, "and at the front")
    keyPress(Qt.Key_End)
    compare(fathom.selectedIndex, 2)
    keyPress(Qt.Key_Tab)
    compare(fathom.selectedIndex, 0, "Tab still wraps")
    keyPress(Qt.Key_PageDown)
    compare(fathom.selectedIndex, 2)
    keyRelease(Qt.Key_Alt)
    tryCompare(Hyprland, "dispatches", switchedTo("c3"), 1000)
  }

  function test_left_right_and_digits_move_between_workspaces() {
    const fathom = createFathom()
    openHeld(fathom)
    compare(fathom.selectedIndex, 1)
    keyPress(Qt.Key_Right, Qt.AltModifier)
    compare(fathom.selectedIndex, 2, "workspace 2's most recent window")
    keyPress(Qt.Key_Right)
    compare(fathom.selectedIndex, 2, "no workspace further right")
    keyPress(Qt.Key_Left)
    compare(fathom.selectedIndex, 0, "workspace 1's most recent window")
    // keyPress, not keyClick: keyClick would also release Alt, which commits.
    keyPress(Qt.Key_2, Qt.AltModifier)
    compare(fathom.selectedIndex, 2)
    keyClick(Qt.Key_1)
    compare(fathom.selectedIndex, 0)
    keyClick(Qt.Key_7)
    compare(fathom.selectedIndex, 0, "an empty workspace number changes nothing")
    verify(fathom.opened)
  }

  function test_typing_filters_and_escape_clears_first() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    wait(0)
    keyClick(Qt.Key_C)
    compare(fathom.filterText, "c")
    compare(fathom.order, [2], "only Window c3 matches")
    compare(fathom.selectedIndex, 2, "the best match is selected")
    keyClick(Qt.Key_3)
    compare(fathom.filterText, "c3", "digits join a filter being typed")
    keyClick(Qt.Key_Z)
    compare(fathom.order.length, 0)
    compare(fathom.selectedIndex, -1)
    keyPress(Qt.Key_Return)
    verify(fathom.opened, "Enter with nothing shown does nothing")
    keyPress(Qt.Key_Backspace)
    compare(fathom.filterText, "c3")
    compare(fathom.selectedIndex, 2)
    keyPress(Qt.Key_Escape)
    compare(fathom.filterText, "")
    verify(fathom.opened, "the first Escape clears the filter")
    compare(fathom.order.length, 3)
    keyPress(Qt.Key_Escape)
    verify(!fathom.opened)
    wait(250)
    compare(Hyprland.dispatches.length, 0)
  }

  function findText(item, text) {
    if (item.text === text) return item
    for (let i = 0; i < item.children.length; i++) {
      const found = findText(item.children[i], text)
      if (found) return found
    }
    return null
  }

  function test_the_field_speaks_the_catalog_and_english_without_a_string() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    wait(0)
    const view = fathom.fieldView
    verify(view.translations !== null, "Catalog.qml loads where the shell has Commons.Translations")
    verify(findText(view, "type to filter"), "a string the catalog lacks stays English")
    view.translations.strings = { "filter.placeholder": "süzmek için yazın" }
    compare(view.tr.t("filter.placeholder", "type to filter"), "süzmek için yazın")
    verify(findText(view, "süzmek için yazın"), "a language switch re-renders the labels")
    compare(view.tr.t("hint.close", "close"), "close")
  }

  function test_alt_letters_filter_while_holding() {
    const fathom = createFathom()
    openHeld(fathom)
    // Alt+letter can arrive without text; the key code stands in for it.
    fathom.handleKey(Qt.Key_B, Qt.AltModifier, "")
    compare(fathom.filterText, "b")
    compare(fathom.selectedIndex, 1)
    FakeSystem.press("fathom", "release")
    tryCompare(Hyprland, "dispatches", switchedTo("b2"), 1000)
  }

  function test_release_with_nothing_matching_cancels() {
    const fathom = createFathom()
    openHeld(fathom)
    fathom.setFilter("nothing like this")
    FakeSystem.press("fathom", "release")
    verify(!fathom.opened)
    wait(250)
    compare(Hyprland.dispatches.length, 0)
  }

  function test_space_keeps_the_field_open_after_alt() {
    const fathom = createFathom()
    openHeld(fathom)
    keyPress(Qt.Key_Space, Qt.AltModifier)
    verify(fathom.pinned)
    compare(fathom.mode, "browse")
    FakeSystem.press("fathom", "release")
    keyRelease(Qt.Key_Alt)
    verify(fathom.opened, "releasing Alt no longer commits")
    FakeSystem.press("fathom", "next")
    compare(fathom.mode, "browse", "a chord step keeps a pinned field pinned")
    compare(fathom.selectedIndex, 2)
    keyPress(Qt.Key_Return)
    verify(!fathom.opened)
    tryCompare(Hyprland, "dispatches", switchedTo("c3"), 1000)
  }

  function test_wheel_and_touchpad_dive() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 3)
    mouseWheel(fathom.fieldView, 20, 20, 0, -120)
    compare(fathom.selectedIndex, 1, "a notch down dives one window")
    mouseWheel(fathom.fieldView, 20, 20, 0, 120)
    compare(fathom.selectedIndex, 0, "a notch up rises one")
    // Touchpad pixels add up before they step.
    fathom.wheel(0, -30, 0, 0)
    compare(fathom.selectedIndex, 0)
    fathom.wheel(0, -40, 0, 0)
    compare(fathom.selectedIndex, 1)
    // Sideways moves between workspaces.
    fathom.wheel(0, 0, -120, 0)
    compare(fathom.selectedIndex, 2)
  }

  function test_a_fast_sideways_swipe_crosses_as_many_workspaces() {
    setUpDesktop([toplevel("a1", 1, 0), toplevel("b2", 2, 1), toplevel("c3", 3, 2)])
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    compare(fathom.selectedIndex, 0)
    fathom.wheel(0, 0, -240, 0)
    compare(fathom.selectedIndex, 2, "two steps sideways cross two workspaces")
    fathom.wheel(0, 0, 240, 0)
    compare(fathom.selectedIndex, 0, "and two back")
  }

  function test_a_window_that_closes_leaves_the_field() {
    const fathom = createFathom()
    openHeld(fathom)
    compare(fathom.selectedIndex, 1)
    Hyprland.rawEvent({ name: "closewindow", data: "b2" })
    compare(fathom.order, [0, 2])
    compare(fathom.selectedIndex, 2, "the selection moves to the window behind")
    // The same when the toplevel list changes without an event.
    Hyprland.toplevels = { values: [Hyprland.toplevels.values[0], Hyprland.toplevels.values[2]] }
    verify(fathom.opened)
    FakeSystem.press("fathom", "release")
    tryCompare(Hyprland, "dispatches", switchedTo("c3"), 1000)
  }

  function test_no_focus_request_for_a_window_gone_before_it() {
    const fathom = createFathom()
    openHeld(fathom)
    FakeSystem.press("fathom", "release")
    verify(!fathom.opened)
    // b2 closes during the short wait for the overlay to go.
    Hyprland.toplevels = { values: [Hyprland.toplevels.values[0], Hyprland.toplevels.values[2]] }
    wait(250)
    compare(Hyprland.dispatches.length, 0)
  }

  function test_quick_alt_tab_never_reveals_the_field() {
    const fathom = createFathom()
    FakeSystem.press("fathom", "next")
    verify(fathom.opened)
    verify(!fathom.revealed, "hold mode waits before drawing")
    compare(fathom.fieldView.opacity, 0)
    FakeSystem.press("fathom", "release")
    verify(!fathom.revealed)
    tryCompare(Hyprland, "dispatches", switchedTo("b2"), 1000)
    FakeSystem.press("fathom", "next")
    tryVerify(function() { return fathom.revealed }, 1000, "a held switch draws after the delay")
    FakeSystem.ipc("fathom").cancel()
    FakeSystem.ipc("fathom").open()
    verify(fathom.revealed, "browsing draws at once")
  }

  function test_map_hover_selects_only_after_the_pointer_moves() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 3)
    const tile = fathom.fieldView.map.tileFor(2)
    verify(tile !== null, "workspace 2 shows window c3")
    tryVerify(function() { return tile.width > 4 })
    // The first pointer event only primes: a pointer resting there when the
    // field opened selects nothing.
    mouseMove(tile, tile.width / 2, tile.height / 2)
    compare(fathom.selectedIndex, 0)
    mouseMove(tile, tile.width / 2 + 4, tile.height / 2 + 1)
    compare(fathom.selectedIndex, 2)
    mouseClick(tile, tile.width / 2, tile.height / 2)
    tryVerify(function() { return !fathom.opened }, 1000)
    tryCompare(Hyprland, "dispatches", switchedTo("c3"), 1000)
  }

  function test_map_shows_every_workspace() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    compare(fathom.groups.length, 2)
    compare(fathom.groups[0].label, "1")
    compare(fathom.groups[0].entries, [0, 1])
    compare(fathom.groups[0].onScreen, true)
    compare(fathom.groups[1].entries, [2])
    compare(fathom.groups[1].onScreen, false)
    const state = JSON.parse(FakeSystem.ipc("fathom").state())
    compare(state.workspaces, 2)
    compare(state.shown, 3)
  }

  function test_focus_goes_out_as_soon_as_hyprland_restores_focus() {
    const fathom = createFathom()
    FakeSystem.press("fathom", "next")
    FakeSystem.press("fathom", "release")
    compare(Hyprland.dispatches.length, 0, "not while the grab may still be in place")
    // An empty address (a layer took focus) is not the restore.
    Hyprland.rawEvent({ name: "activewindowv2", data: "" })
    compare(Hyprland.dispatches.length, 0)
    Hyprland.rawEvent({ name: "activewindowv2", data: "a1" })
    compare(Hyprland.dispatches, switchedTo("b2"), "right on the restore")
    wait(250)
    compare(Hyprland.dispatches.length, 2, "and only once")
  }

  function test_caption_click_focuses_and_the_filter_pill_is_not_empty_space() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 3)
    keyClick(Qt.Key_B)
    compare(fathom.selectedIndex, 1)
    const view = fathom.fieldView
    // The filter pill sits at the top left.
    mouseClick(view, view.margin + 10, view.margin + 10)
    verify(fathom.opened, "a click on the filter pill keeps the field open")
    // The caption sits just above the map, at the front card's left edge.
    const captionY = view.height - view.margin - view.mapHeight - view.captionHeight / 2 - 14 * view.unit
    mouseClick(view, view.stage.frontX - view.stage.frontWidth / 2 + 60, captionY)
    tryVerify(function() { return !fathom.opened }, 1000)
    tryCompare(Hyprland, "dispatches", switchedTo("b2"), 1000)
  }

  function test_a_window_that_stops_delivering_frames_shows_its_last_snapshot() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 3)
    tryVerify(function() { return JSON.parse(FakeSystem.ipc("fathom").state()).snapshots === 3 }, 3000,
      "every card with a frame keeps a snapshot")
    FakeSystem.ipc("fathom").cancel()

    // b2 is now parked beside the screen: no frames any more.
    const parked = toplevel("b2", 1, 1, { contentReady: false })
    parked.lastIpcObject.at = [5000, 0]
    Hyprland.toplevels = { values: [Hyprland.toplevels.values[0], parked, Hyprland.toplevels.values[2]] }
    Hyprland.monitors = { values: [{ name: "eDP-1", x: 0, y: 0, width: 1600, height: 1000, scale: 1, activeWorkspace: { id: 1 } }] }
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 3)
    const card = fathom.fieldView.planeAt(1)
    verify(!card.hasContent)
    verify(card.parked, "the card knows why no frame comes")
    verify(card.showsSnapshot, "it shows the last frame seen instead")
    const rows = JSON.parse(FakeSystem.ipc("fathom").captures())
    compare(rows[1].snapshot, true)
    compare(rows[1].parked, true)
    FakeSystem.ipc("fathom").cancel()

    // A snapshot leaves with its window.
    Hyprland.rawEvent({ name: "closewindow", data: "b2" })
    compare(JSON.parse(FakeSystem.ipc("fathom").state()).snapshots, 2)
  }

  // layout = "row": only "row" (any case, trimmed) turns it on; the stack is
  // the default. The row puts the selection in the middle and the passed
  // window on its left, and the sounding line lies flat with nothing beside
  // the cards.
  function test_layout_row_only_on_row() {
    FakeSystem.surfaceWidth = 1600
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 3)
    const view = fathom.fieldView
    const cases = [["", false], ["stack", false], ["row", true], [" ROW ", true], ["true", false]]
    for (let i = 0; i < cases.length; i++) {
      Commons.Color.shellValues = ({ "fathom.layout": cases[i][0] })
      compare(view.appearance.rowLayout, cases[i][1], JSON.stringify(cases[i][0]))
      compare(view.flatGauge !== null, cases[i][1], "the flat line exists only in the row")
      compare(view.gauge.visible, !cases[i][1])
    }
    Commons.Color.shellValues = ({ "fathom.layout": "row" })
    fathom.select(1)
    const passed = view.planeAt(0)
    const front = view.planeAt(1)
    tryVerify(function() { return front.selected && Math.abs(front.r) < 0.001 }, 2000)
    fuzzyCompare(front.x + front.width / 2, view.stage.frontX, 0.01)
    verify(passed.opacity > 0.5, "the passed window stays in the row")
    verify(passed.x + passed.width / 2 < front.x + front.width / 2, "on the left")
    verify(view.planeAt(2).x > front.x, "the older one on the right")
    // The header on the right is mirrored so its title shows beside the card
    // in front; on the left, and in the stack, it is not.
    const rightHeader = findChild(view.planeAt(2), "cardHeader")
    verify(rightHeader.LayoutMirroring.enabled)
    verify(!findChild(passed, "cardHeader").LayoutMirroring.enabled)
    Commons.Color.shellValues = ({})
    verify(!rightHeader.LayoutMirroring.enabled)
  }

  // The row captures every card it shows: two steps passed is still in view,
  // where the stack has let it go.
  function test_the_row_captures_the_cards_it_shows() {
    FakeSystem.surfaceWidth = 1600
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 3)
    const view = fathom.fieldView
    fathom.select(2)
    const passed = view.planeAt(0)
    tryVerify(function() { return Math.abs(passed.r + 2) < 0.001 }, 2000)
    verify(!passed.capturing, "the stack has let it go")
    Commons.Color.shellValues = ({ "fathom.layout": "row" })
    verify(passed.capturing, "the row still shows it")
    verify(passed.opacity > 0)
  }

  function test_the_flat_sounding_line_picks_by_depth_and_the_lead_follows() {
    FakeSystem.surfaceWidth = 1200
    Commons.Color.shellValues = ({ "fathom.layout": "row" })
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 3)
    const gauge = fathom.fieldView.flatGauge
    verify(gauge.visible)
    compare(gauge.marks.length, 3)
    verify(gauge.maxRows >= 3, "windows used at nearly the same moment stack up before a +N")
    const x = Layout.soundingY(Math.log(3) / Math.LN2, gauge.lineStart, gauge.lineEnd)
    mouseClick(gauge, x, gauge.marksBottom - 4)
    compare(fathom.selectedIndex, 2)
    tryVerify(function() { return Math.abs(gauge.leadDepth - fathom.field[2].depth) < 1e-3 }, 1000,
      "the lead runs out to the selection")
    // Dragging back to the surface.
    mousePress(gauge, x, gauge.marksBottom - 4)
    mouseMove(gauge, gauge.lineStart, gauge.marksBottom - 4)
    mouseRelease(gauge, gauge.lineStart, gauge.marksBottom - 4)
    compare(fathom.selectedIndex, 0)
    verify(fathom.opened)
  }

  function test_the_sounding_line_picks_by_depth_and_the_lead_follows() {
    FakeSystem.surfaceWidth = 1200
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 3)
    const gauge = fathom.fieldView.gauge
    verify(gauge.visible, "shown on a screen wide enough")
    compare(gauge.marks.length, 3)
    // c3 sits log2(3) fathoms down (seeded two steps back).
    const y = Layout.soundingY(Math.log(3) / Math.LN2, gauge.lineTop, gauge.lineBottom)
    mouseClick(gauge, gauge.lineX + 12, y)
    compare(fathom.selectedIndex, 2)
    tryVerify(function() { return Math.abs(gauge.leadDepth - fathom.field[2].depth) < 1e-3 }, 1000,
      "the lead goes down to the selection")
    // Dragging back up to the surface.
    mousePress(gauge, gauge.lineX + 12, y)
    mouseMove(gauge, gauge.lineX + 12, gauge.lineTop)
    mouseRelease(gauge, gauge.lineX + 12, gauge.lineTop)
    compare(fathom.selectedIndex, 0)
    verify(fathom.opened)
  }

  function test_space_separates_filter_words_while_holding() {
    const fathom = createFathom()
    openHeld(fathom)
    fathom.handleKey(Qt.Key_W, Qt.AltModifier, "")
    keyPress(Qt.Key_Space, Qt.AltModifier)
    compare(fathom.filterText, "w ", "a space between words, not a pin")
    verify(!fathom.pinned)
    fathom.handleKey(Qt.Key_C, Qt.AltModifier, "")
    compare(fathom.order, [2], "both words must match: Window c3")
    fathom.setFilter("")
    keyPress(Qt.Key_Space, Qt.AltModifier)
    verify(fathom.pinned, "with no filter, Space keeps the field open")
  }

  function test_clicks_before_the_field_is_drawn_do_nothing() {
    const fathom = createFathom()
    FakeSystem.press("fathom", "next")
    verify(!fathom.revealed)
    mouseClick(fathom.fieldView, 10, fathom.fieldView.height - 10)
    verify(fathom.opened, "an invisible dismiss area does not cancel")
    tryVerify(function() { return fathom.revealed }, 1000)
    mouseClick(fathom.fieldView, 10, fathom.fieldView.height - 10)
    verify(!fathom.opened, "once drawn, it does")
  }

  function test_fresh_snapshots_are_kept_and_gone_windows_lose_theirs() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryVerify(function() { return Object.keys(fathom.snapshots).length === 3 }, 3000)
    const first = fathom.snapshots["b2"].takenAt
    FakeSystem.ipc("fathom").cancel()
    FakeSystem.ipc("fathom").open()
    wait(700)
    compare(fathom.snapshots["b2"].takenAt, first, "a fresh snapshot is not taken again")
    FakeSystem.ipc("fathom").cancel()
    // b2 goes without a closewindow event.
    Hyprland.toplevels = { values: [Hyprland.toplevels.values[0], Hyprland.toplevels.values[2]] }
    verify(!("b2" in fathom.snapshots))
    compare(Object.keys(fathom.snapshots).length, 2)
  }

  // A grab finishes in a later event. A frame that arrives after its window
  // closed, or went without a closewindow event, is not kept.
  function test_a_grab_that_finishes_after_its_window_went_keeps_nothing() {
    const fathom = createFathom()
    const frame = { url: "image://grab/late" }
    const b2 = Hyprland.toplevels.values[1]

    const ticket = fathom.snapshotTicket("b2", b2)
    verify(fathom.keepSnapshot(ticket, frame), "a frame of a window still there is kept")
    verify("b2" in fathom.snapshots)
    verify(!fathom.keepSnapshot(ticket, frame), "a ticket is good for one frame")

    const closing = fathom.snapshotTicket("0xb2", b2)
    Hyprland.rawEvent({ name: "closewindow", data: "b2" })
    verify(!("b2" in fathom.snapshots), "the close took the snapshot")
    verify(!fathom.keepSnapshot(closing, frame), "the frame arrives after the close")
    verify(!("b2" in fathom.snapshots), "and does not bring the snapshot back")

    // Still listed when the frame arrives: the close alone voided the ticket.
    const early = fathom.snapshotTicket("a1", Hyprland.toplevels.values[0])
    Hyprland.rawEvent({ name: "closewindow", data: "a1" })
    verify(Hyprland.toplevels.values[0].address === "a1")
    verify(!fathom.keepSnapshot(early, frame))
    verify(!("a1" in fathom.snapshots))

    const vanishing = fathom.snapshotTicket("c3", Hyprland.toplevels.values[2])
    Hyprland.toplevels = { values: [Hyprland.toplevels.values[0], Hyprland.toplevels.values[1]] }
    verify(!fathom.keepSnapshot(vanishing, frame), "the window went without a closewindow event")
    verify(!("c3" in fathom.snapshots))
    compare(fathom.snapshotTickets.length, 0)
  }

  // Hyprland reuses addresses: a frame of the window that had the address
  // before never becomes the snapshot of the window that has it now.
  function test_a_grab_of_the_window_that_had_the_address_before_keeps_nothing() {
    const fathom = createFathom()
    const frame = { url: "image://grab/old" }
    const old = Hyprland.toplevels.values[1]
    const ticket = fathom.snapshotTicket("b2", old)
    // Another window at b2, in one change of the list: no close event, and
    // the address never absent.
    const replacement = toplevel("b2", 1, 1)
    Hyprland.toplevels = { values: [Hyprland.toplevels.values[0], replacement, Hyprland.toplevels.values[2]] }
    verify(!fathom.keepSnapshot(ticket, frame), "the old window's frame is refused")
    verify(!("b2" in fathom.snapshots))
    const fresh = fathom.snapshotTicket("b2", replacement)
    verify(fathom.keepSnapshot(fresh, frame), "the new window's own frame is kept")
    verify("b2" in fathom.snapshots)
  }

  // No more tickets wait than snapshots are kept; an older one is void.
  function test_waiting_grabs_are_bounded() {
    const fathom = createFathom()
    const a1 = Hyprland.toplevels.values[0]
    const first = fathom.snapshotTicket("a1", a1)
    for (let i = 0; i < fathom.snapshotLimit; i++) fathom.snapshotTicket("a1", a1)
    compare(fathom.snapshotTickets.length, fathom.snapshotLimit)
    verify(!fathom.keepSnapshot(first, { url: "image://grab/first" }))
    verify(!("a1" in fathom.snapshots))
  }


  // never seen keeps its icon.
  function test_map_tiles_show_the_last_frame_seen() {
    setUpDesktop([toplevel("a1", 1, 0), toplevel("b2", 1, 1), toplevel("c3", 2, 2), toplevel("d4", 2, 3, { contentReady: false })])
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryVerify(function() { return Object.keys(fathom.snapshots).length === 3 }, 3000)
    const seen = fathom.fieldView.map.tileFor(1)
    tryVerify(function() { return seen.showsFrame }, 1000, "a seen window shows its last frame")
    compare(seen.snapshot.url, fathom.snapshots["b2"].url, "the frame its card kept")
    const unseen = fathom.fieldView.map.tileFor(3)
    verify(unseen.snapshot === null)
    verify(!unseen.showsFrame, "a window never seen shows its icon")
  }

  // Omarchy switches themes live: the open field re-colors, down to every
  // card, the gauge and the map.
  function test_the_field_follows_a_light_theme() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryVerify(function() { return fathom.revealed }, 1000)
    const view = fathom.fieldView
    verify(!view.theme.light, "the stub palette is dark")
    try {
      Commons.Color.foreground = "#575279"
      Commons.Color.background = "#faf4ed"
      Commons.Color.accent = "#56949f"
      Commons.Color.urgent = "#b4637a"
      verify(view.theme.light, "rose-pine is light")
      compare(view.theme.text, "#575279")
      verify(view.theme.textSoft !== "#cecacd", "its pale muted color is not text")
      verify(view.planeAt(0).theme.light, "the cards follow")
      verify(view.gauge.theme.light, "the gauge follows")
      verify(view.map.theme.light, "the map follows")
    } finally {
      Commons.Color.foreground = "#ccd0cf"
      Commons.Color.background = "#171717"
      Commons.Color.accent = "#f25623"
      Commons.Color.urgent = "#e0463a"
    }
    verify(!view.theme.light)
  }

  // Alt+Tab opens one window deep: the focused window's card sits faded out
  // behind the camera, still captured, and keeps a frame for the map.
  function test_the_window_you_were_on_keeps_a_frame() {
    const fathom = createFathom()
    FakeSystem.press("fathom", "next")
    tryVerify(function() { return fathom.revealed }, 1000)
    verify(!fathom.fieldView.planeAt(0).visible, "its card has faded out behind the camera")
    tryVerify(function() { return "a1" in fathom.snapshots }, 3000, "and still keeps a frame")
    tryVerify(function() { return fathom.fieldView.map.tileFor(0).showsFrame }, 1000, "which the map shows")
  }

  TextMetrics {
    id: metrics
  }

  function textsIn(item, list) {
    if (item.textFormat !== undefined) list.push(item)
    for (let i = 0; i < item.children.length; i++) textsIn(item.children[i], list)
    return list
  }

  function within(item, ancestor) {
    for (let at = item; at; at = at.parent) if (at === ancestor) return true
    return false
  }

  // A title comes from another program: markup in it is shown as typed, and
  // no Text in the field reads markup, the fixed labels included.
  function test_a_title_with_markup_is_shown_as_typed() {
    const title = '<b>x</b><img src="http://127.0.0.1:9/a.png">'
    const windows = [toplevel("a1", 1, 0), toplevel("b2", 1, 1), toplevel("c3", 2, 2)]
    windows[1].title = title
    setUpDesktop(windows)
    const fathom = createFathom()
    FakeSystem.press("fathom", "next")
    tryVerify(function() { return fathom.revealed }, 1000)
    compare(fathom.selectedIndex, 1)
    const view = fathom.fieldView
    const card = view.planeAt(1)
    const shows = function(text) {
      metrics.font = text.font
      metrics.text = title
      return text.text === title && text.textFormat === Text.PlainText
        && Math.abs(text.implicitWidth - metrics.advanceWidth) < 2
    }
    verify(textsIn(card, []).some(shows), "the card's header shows the title as typed")
    const planes = []
    for (let i = 0; i < view.planeCount; i++) planes.push(view.planeAt(i))
    const caption = textsIn(view, []).filter(function(text) {
      return !within(text, view.map) && !planes.some(function(plane) { return within(text, plane) })
    })
    verify(caption.some(shows), "the caption shows the title as typed")
    const texts = textsIn(view, [])
    verify(texts.length > 20, "found the field's Text items (" + texts.length + ")")
    for (let i = 0; i < texts.length; i++)
      compare(texts[i].textFormat, Text.PlainText, "plain text: \"" + texts[i].text + "\"")
  }

  // A window's app id and class are its own choice: a path in them is never
  // opened as its icon, nor handed to the icon theme (Qt opens an absolute
  // icon name as a file). A desktop entry's own icon path still works.
  function test_an_icon_path_comes_only_from_the_desktop_entry() {
    const windows = [toplevel("a1", 1, 0), toplevel("b2", 1, 1), toplevel("c3", 2, 2)]
    windows[1].wayland.appId = "/etc/passwd"
    windows[1].lastIpcObject["class"] = "/etc/passwd"
    windows[2].wayland.appId = "fathom-test-app"
    setUpDesktop(windows)
    FakeSystem.desktopEntries = { "fathom-test-app": { name: "Test App", icon: "/opt/fathom-test/icon.png" } }
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 3)
    compare(fathom.field[1].icon, "", "a class that is a path gets no icon")
    compare(fathom.field[2].icon, "file:///opt/fathom-test/icon.png", "a desktop entry's absolute Icon still works")
    compare(fathom.field[2].appName, "Test App")
    verify(FakeSystem.iconRequests.indexOf("foot") !== -1, "a plain app id is still looked up in the icon theme")
    verify(FakeSystem.iconRequests.every(function(name) { return name.indexOf("/") === -1 }),
      "no path reached the icon theme: " + JSON.stringify(FakeSystem.iconRequests))
  }

  // The planes' model mirrors the field in a ListModel whose rows update in
  // place, so reopening with the same windows keeps the delegates it has
  // instead of destroying and rebuilding every card.
  function test_planes_survive_close_and_are_reused() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 3)
    const first = fathom.fieldView.planeAt(0)
    verify(first !== null)
    FakeSystem.ipc("fathom").cancel()
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 3)
    verify(fathom.fieldView.planeAt(0) === first, "the first opening's delegate is reused")
    compare(fathom.fieldView.planeAt(0).entry.address, "a1")
    verify(first.entry === fathom.field[0], "the kept delegate shows the fresh entry itself, not a copy")
  }

  // Reopening with fewer windows trims the rows to the new field, and each
  // row follows its window; while closed the kept delegates stay hidden with
  // their captures off.
  function test_plane_rows_follow_the_field_on_reopen() {
    const fathom = createFathom()
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 3)
    FakeSystem.ipc("fathom").cancel()
    const kept = fathom.fieldView.planeAt(0)
    verify(kept !== null, "the delegate survives the close")
    compare(kept.capturing, false, "a closed field captures nothing")
    tryVerify(function() { return !kept.visible }, 1000, "the kept delegate stays hidden while closed")
    Hyprland.toplevels = { values: [toplevel("a1", 1, 0), toplevel("b2", 1, 1)] }
    Hyprland.activeToplevel = Hyprland.toplevels.values[0]
    FakeSystem.ipc("fathom").open()
    tryCompare(fathom.fieldView, "planeCount", 2)
    compare(fathom.fieldView.planeAt(0).entry.address, "a1")
    compare(fathom.fieldView.planeAt(1).entry.address, "b2")
  }
}
