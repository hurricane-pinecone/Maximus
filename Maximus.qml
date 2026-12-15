import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Maximus: a keyboard picker for the windows Super + M sent to the
// dock (they wait on special:minimized), each with a preview.
//
//   ← → / Tab / Shift+Tab   move        ↑ ↓   move a row
//   1–9                      restore that window
//   Return                   restore the selected window
//   Esc                      close
//
// Restoring works like a click in the dock: the window comes back to the
// workspace in front of you, focused and on top. With only one window
// minimized, opening the picker restores it straight away.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool opened: false
  property int selectedIndex: 0
  property var windows: []

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // The menu's surface tokens, so themes that style the menu style this too.
  property color background: Commons.Color.menu.background
  property color foreground: Commons.Color.menu.text
  property color border: Commons.Color.menu.border
  property var borderSpec: Border.surfaceSpec("menu", "border", border, Math.max(1, Style.space(2)))
  property color scrim: Commons.Color.menu.scrim
  property color selectedBackground: Commons.Color.menu.selectedBackground
  property color selectedText: Commons.Color.menu.selectedText
  readonly property int cornerRadius: Style.cornerRadius
  property string fontFamily: Style.font.menuFamily
  property int contentMargin: Style.spacing.panelPadding
  property int contentSpacing: Style.spacing.panelGap

  property int previewWidth: Style.space(260)
  property int previewHeight: Style.space(160)
  property int tilePadding: Style.spacing.lg
  property int labelHeight: Math.max(Style.space(22), Style.font.body + Style.spacing.md)
  property int tileWidth: previewWidth + tilePadding * 2
  property int tileHeight: previewHeight + labelHeight + tilePadding * 2 + Style.spacing.md
  property int maxColumns: Math.max(1, Math.floor((panel.width - Style.gapsOut * 4 - contentMargin * 2) / (tileWidth + Style.spacing.md)))
  property int columns: Math.max(1, Math.min(4, maxColumns, windows.length))

  readonly property string pluginId: (manifest && manifest.id) || "maximus"

  function isMinimized(toplevel) {
    return !!toplevel && !!toplevel.workspace && toplevel.workspace.name === "special:minimized"
  }

  function collectWindows() {
    var out = []
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++)
      if (root.isMinimized(toplevels[i]) && toplevels[i].wayland) out.push(toplevels[i])
    return out
  }

  function refresh() {
    root.windows = root.collectWindows()
    if (root.selectedIndex >= root.windows.length) root.selectedIndex = Math.max(0, root.windows.length - 1)
  }

  function open(payloadJson) {
    root.selectedIndex = 0
    root.refresh()
    // Nothing to pick between: bring the one window straight back.
    if (root.windows.length === 1) {
      root.restore(0)
      return
    }
    root.opened = true
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function close() {
    root.opened = false
  }

  function dismiss() {
    root.opened = false
    if (root.shell && typeof root.shell.hide === "function") root.shell.hide(root.pluginId)
  }

  function toggle() {
    if (root.opened) root.dismiss()
    else root.open("{}")
  }

  function move(delta) {
    var count = root.windows.length
    if (count === 0) return
    pointerGate.reset()
    root.selectedIndex = (root.selectedIndex + delta + count) % count
  }

  function moveRow(delta) {
    var count = root.windows.length
    if (count === 0) return
    pointerGate.reset()
    var next = root.selectedIndex + delta * root.columns
    if (next >= 0 && next < count) root.selectedIndex = next
  }

  function iconFor(toplevel) {
    var appId = toplevel && toplevel.wayland ? String(toplevel.wayland.appId || "") : ""
    var entry = appId ? DesktopEntries.heuristicLookup(appId) : null
    var names = [entry ? entry.icon : "", appId, appId.toLowerCase(), "application-x-executable"]
    for (var i = 0; i < names.length; i++) {
      if (!names[i]) continue
      var path = Quickshell.iconPath(names[i], true)
      if (path.length > 0) return path
    }
    return ""
  }

  // As the dock does: back to the workspace in front of you, without the
  // move animation, then focused and on top.
  function restore(index) {
    var toplevel = root.windows[index]
    if (!toplevel) return
    var address = String(toplevel.address || "").trim()
    if (address && address.indexOf("0x") !== 0) address = "0x" + address
    root.dismiss()
    if (!/^0x[0-9a-f]+$/i.test(address)) {
      if (toplevel.wayland) toplevel.wayland.activate()
      return
    }
    var monitor = Hyprland.focusedMonitor
    var workspace = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
    if (!(workspace >= 1)) return
    var target = "window = \"address:" + address + "\""
    Hyprland.dispatch("hl.dsp.window.set_prop({ prop = \"no_anim\", value = \"1\", " + target + " })")
    Hyprland.dispatch("hl.dsp.window.move({ workspace = \"" + workspace + "\", " + target + " })")
    Hyprland.dispatch("hl.dsp.focus({ " + target + " })")
    Hyprland.dispatch("hl.dsp.window.alter_zorder({ mode = \"top\", " + target + " })")
    noAnimReset.address = address
    noAnimReset.restart()
  }

  Timer {
    id: noAnimReset
    property string address: ""
    interval: 400
    onTriggered: if (address)
      Hyprland.dispatch("hl.dsp.window.set_prop({ prop = \"no_anim\", value = \"unset\", window = \"address:" + address + "\" })")
  }

  // Windows minimized, restored or closed while the picker is open.
  Connections {
    target: Hyprland
    enabled: root.opened
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      if (name === "movewindowv2" || name === "closewindow" || name === "openwindow") refreshLater.restart()
    }
  }

  Timer {
    id: refreshLater
    interval: 50
    onTriggered: root.refresh()
  }

  PointerMoveGate {
    id: pointerGate
    referenceItem: card
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    WlrLayershell.namespace: "maximus"

    Rectangle {
      anchors.fill: parent
      color: root.scrim
    }

    MouseArea {
      anchors.fill: parent
      onClicked: root.dismiss()
    }

    BorderSurface {
      id: card
      anchors.centerIn: parent
      width: Math.max(Style.space(340), content.implicitWidth + card.contentLeftInset + card.contentRightInset)
      height: content.implicitHeight + card.contentTopInset + card.contentBottomInset
      radius: root.cornerRadius
      color: root.background
      borderSpec: root.borderSpec
      padding: root.contentMargin

      MouseArea { anchors.fill: parent; onClicked: {} }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function(event) {
          var key = Util.readingKey(event)
          if (event.key === Qt.Key_Escape) {
            root.dismiss()
          } else if (event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) {
            root.move(-1)
          } else if (event.key === Qt.Key_Tab) {
            root.move(1)
          } else if (key === Qt.Key_Left) {
            root.move(-1)
          } else if (key === Qt.Key_Right) {
            root.move(1)
          } else if (event.key === Qt.Key_Up) {
            root.moveRow(-1)
          } else if (event.key === Qt.Key_Down) {
            root.moveRow(1)
          } else if (event.key === Qt.Key_Home) {
            root.selectedIndex = 0
          } else if (event.key === Qt.Key_End) {
            root.selectedIndex = Math.max(0, root.windows.length - 1)
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            root.restore(root.selectedIndex)
          } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
            root.restore(event.key - Qt.Key_1)
          } else {
            return
          }
          event.accepted = true
        }
      }

      Column {
        id: content
        x: card.contentLeftInset
        y: card.contentTopInset
        spacing: root.contentSpacing

        Text {
          textFormat: Text.PlainText
          text: strings.t("title")
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.heading
          font.bold: true
        }

        Text {
          visible: root.windows.length === 0
          textFormat: Text.PlainText
          text: strings.t("empty")
          color: root.foreground
          opacity: 0.7
          font.family: root.fontFamily
          font.pixelSize: Style.font.title
        }

        Grid {
          visible: root.windows.length > 0
          columns: root.columns
          spacing: Style.spacing.md

          Repeater {
            model: root.windows

            delegate: Rectangle {
              id: tile
              required property int index
              required property var modelData

              readonly property bool selected: index === root.selectedIndex

              width: root.tileWidth
              height: root.tileHeight
              radius: root.cornerRadius
              color: selected ? root.selectedBackground : "transparent"

              Item {
                id: previewBox
                x: root.tilePadding
                y: root.tilePadding
                width: root.previewWidth
                height: root.previewHeight

                // A frame, so a mostly empty window still reads as a window.
                Rectangle {
                  anchors.centerIn: preview
                  width: preview.width + 2
                  height: preview.height + 2
                  visible: preview.hasContent
                  color: "transparent"
                  border.width: 1
                  border.color: Qt.alpha(root.foreground, 0.18)
                }

                ScreencopyView {
                  id: preview
                  anchors.centerIn: parent
                  // Captured once each time the picker opens, at the size
                  // shown, keeping the window's shape.
                  captureSource: root.opened ? tile.modelData.wayland : null
                  live: false
                  paintCursor: false
                  constraintSize: Qt.size(previewBox.width, previewBox.height)
                  width: implicitWidth > 0 ? implicitWidth : previewBox.width
                  height: implicitHeight > 0 ? implicitHeight : previewBox.height
                }

                // Until the capture arrives, or if it can't be taken: the icon.
                Image {
                  anchors.centerIn: parent
                  visible: !preview.hasContent
                  width: Style.space(64)
                  height: width
                  sourceSize: Qt.size(width * 2, height * 2)
                  source: root.iconFor(tile.modelData)
                  fillMode: Image.PreserveAspectFit
                  asynchronous: true
                }
              }

              Row {
                x: root.tilePadding
                y: previewBox.y + previewBox.height + Style.spacing.md
                width: root.previewWidth
                height: root.labelHeight
                spacing: Style.spacing.md

                Text {
                  id: number
                  visible: tile.index < 9
                  textFormat: Text.PlainText
                  text: String(tile.index + 1)
                  color: tile.selected ? root.selectedText : root.foreground
                  opacity: 0.6
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  anchors.verticalCenter: parent.verticalCenter
                }

                Image {
                  width: Style.font.heading
                  height: width
                  sourceSize: Qt.size(width * 2, height * 2)
                  source: root.iconFor(tile.modelData)
                  fillMode: Image.PreserveAspectFit
                  asynchronous: true
                  anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                  width: parent.width - x
                  textFormat: Text.PlainText
                  text: String(tile.modelData.title || (tile.modelData.wayland ? tile.modelData.wayland.appId : "") || "")
                  color: tile.selected ? root.selectedText : root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  elide: Text.ElideRight
                  anchors.verticalCenter: parent.verticalCenter
                }
              }

              MouseArea {
                id: mouseArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: function(mouse) {
                  if (pointerGate.moved(mouseArea, mouse)) root.selectedIndex = tile.index
                }
                onClicked: root.restore(tile.index)
              }
            }
          }
        }
      }
    }
  }
}
