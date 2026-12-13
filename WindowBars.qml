import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Item {
  id: root

  property int pointerX: -1
  property int pointerY: -1
  property bool globalAlwaysVisible: false
  property int cornerIndex: 0
  property bool fillWindowWidth: false
  property bool outsideFrame: false
  property bool settingsLoaded: false

  function parseCursor(value) {
    var raw = String(value || "").trim()
    try {
      var json = JSON.parse(raw)
      if (json && isFinite(Number(json.x)) && isFinite(Number(json.y))) {
        pointerX = Number(json.x)
        pointerY = Number(json.y)
        return
      }
    } catch (e) {}
    var match = raw.match(/(-?\d+)\s*,\s*(-?\d+)/)
    if (match) { pointerX = Number(match[1]); pointerY = Number(match[2]) }
  }

  function loadSettings(content) {
    try {
      var saved = JSON.parse(String(content || "{}"))
      if (typeof saved.globalAlwaysVisible === "boolean") globalAlwaysVisible = saved.globalAlwaysVisible
      if (typeof saved.fillWindowWidth === "boolean") fillWindowWidth = saved.fillWindowWidth
      if (typeof saved.outsideFrame === "boolean") outsideFrame = saved.outsideFrame
      if (Number.isInteger(saved.cornerIndex) && saved.cornerIndex >= 0 && saved.cornerIndex < 4)
        cornerIndex = saved.cornerIndex
    } catch (e) {}
    settingsLoaded = true
  }

  function saveSettings() {
    if (!settingsLoaded) return
    settingsFile.setText(JSON.stringify({
      globalAlwaysVisible: globalAlwaysVisible,
      fillWindowWidth: fillWindowWidth,
      cornerIndex: cornerIndex,
      outsideFrame: outsideFrame
    }) + "\n")
  }

  FileView {
    id: settingsFile
    path: (Quickshell.env("HOME") || "") + "/.local/state/omarchy/settings/window-hover-controls.json"
    watchChanges: true
    printErrors: false
    onLoaded: root.loadSettings(text())
    onLoadFailed: root.settingsLoaded = true
  }

  onGlobalAlwaysVisibleChanged: saveSettings()
  onFillWindowWidthChanged: saveSettings()
  onCornerIndexChanged: saveSettings()
  onOutsideFrameChanged: saveSettings()

  Process {
    id: cursorProcess
    command: ["hyprctl", "-j", "cursorpos"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.parseCursor(text)
    }
  }

  Timer {
    running: true
    repeat: true
    interval: 70
    onTriggered: if (!cursorProcess.running) cursorProcess.running = true
  }

  Component.onCompleted: cursorProcess.running = true

  Repeater {
    model: Hyprland.toplevels.values
    delegate: WindowBar {
      targetWindow: modelData
      pointerX: root.pointerX
      pointerY: root.pointerY
      settingsOwner: root
    }
  }
}
