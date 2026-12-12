import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root

  // The overlay stays mapped but has an empty input region until it is needed,
  // so the application underneath remains fully interactive.
  readonly property var activeWindow: Hyprland.activeToplevel
  property var pinnedWindow: null
  readonly property var shownWindow: (globalAlwaysVisible || alwaysVisible) && pinnedWindow
    ? pinnedWindow : activeWindow
  readonly property var windowHandle: shownWindow ? shownWindow.wayland : null
  readonly property var windowIpc: shownWindow ? shownWindow.lastIpcObject : null
  readonly property string windowAddress: windowIpc && windowIpc.address
    ? String(windowIpc.address)
    : shownWindow && shownWindow.address ? String(shownWindow.address) : ""
  readonly property var monitor: shownWindow && shownWindow.monitor
    ? shownWindow.monitor : Hyprland.focusedMonitor
  readonly property var monitorIpc: monitor ? monitor.lastIpcObject : null
  readonly property string title: shownWindow
    ? String(shownWindow.title || shownWindow.appId || "Window").slice(0, 180)
    : ""

  property int pointerX: -1
  property int pointerY: -1
  property bool controlsShown: false
  property bool alwaysVisible: false
  property bool globalAlwaysVisible: false
  property int cornerIndex: 0
  property bool fillWindowWidth: false
  property bool settingsLoaded: false
  readonly property bool pinnedVisible: alwaysVisible || globalAlwaysVisible
  readonly property bool shownWindowFocused: !!shownWindow && !!shownWindow.activated

  readonly property int triggerSize: Style.space(36)
  readonly property int controlHeight: Style.space(24)
  readonly property int controlsWidth: Style.space(20) * 6 + Style.space(1) * 5 + Style.space(3)
  readonly property int compactWidth: Math.max(
    controlsWidth + Style.space(48),
    Math.min(Style.space(480), Math.ceil(titleMetrics.advanceWidth) + controlsWidth + Style.space(20))
  )
  readonly property int controlWidth: fillWindowWidth && windowWidth > 0
    ? Math.max(compactWidth, windowWidth - cardInset * 2)
    : compactWidth
  readonly property int cardInset: Style.space(4)
  readonly property int windowX: windowIpc && windowIpc.at ? Number(windowIpc.at[0]) : -100000
  readonly property int windowY: windowIpc && windowIpc.at ? Number(windowIpc.at[1]) : -100000
  readonly property int windowWidth: windowIpc && windowIpc.size ? Number(windowIpc.size[0]) : 0
  readonly property int windowHeight: windowIpc && windowIpc.size ? Number(windowIpc.size[1]) : 0
  readonly property int monitorX: monitorIpc ? Number(monitorIpc.x || 0) : 0
  readonly property int monitorY: monitorIpc ? Number(monitorIpc.y || 0) : 0

  readonly property bool cornerOnRight: cornerIndex === 1 || cornerIndex === 2
  readonly property bool cornerOnBottom: cornerIndex === 2 || cornerIndex === 3
  readonly property int cardX: windowX - monitorX
    + (cornerOnRight ? windowWidth - controlWidth - cardInset : cardInset)
  readonly property int cardY: windowY - monitorY
    + (cornerOnBottom ? windowHeight - controlHeight - cardInset : cardInset)
  readonly property int triggerX: windowX + (cornerOnRight ? windowWidth - triggerSize : 0)
  readonly property int triggerY: windowY + (cornerOnBottom ? windowHeight - triggerSize : 0)
  readonly property bool pointerInTrigger: pointerX >= triggerX
    && pointerX < triggerX + triggerSize
    && pointerY >= triggerY
    && pointerY < triggerY + triggerSize
  readonly property bool pointerInCard: pointerX >= cardX + monitorX
    && pointerX < cardX + monitorX + controlWidth
    && pointerY >= cardY + monitorY
    && pointerY < cardY + monitorY + controlHeight
  readonly property bool shouldShowControls: pinnedVisible || pointerInTrigger || pointerInCard
  readonly property bool eligible: !!windowHandle && title !== ""
    && windowWidth > 0 && windowHeight > 0 && !(windowHandle.fullscreen || windowHandle.minimized)

  readonly property var targetScreen: {
    var name = monitor ? monitor.name : ""
    for (var i = 0; i < Quickshell.screens.length; i++) {
      if (Quickshell.screens[i].name === name) return Quickshell.screens[i]
    }
    return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
  }

  TextMetrics {
    id: titleMetrics
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
    text: root.title
  }

  function loadSettings(content) {
    try {
      var saved = JSON.parse(String(content || "{}"))
      if (typeof saved.globalAlwaysVisible === "boolean") globalAlwaysVisible = saved.globalAlwaysVisible
      if (typeof saved.fillWindowWidth === "boolean") fillWindowWidth = saved.fillWindowWidth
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
      cornerIndex: cornerIndex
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

  function parseCursor(value) {
    var raw = String(value || "").trim()
    if (!raw) return
    try {
      var json = JSON.parse(raw)
      if (json && isFinite(Number(json.x)) && isFinite(Number(json.y))) {
        pointerX = Number(json.x)
        pointerY = Number(json.y)
        return
      }
    } catch (e) {}
    var match = raw.match(/(-?\d+)\s*,\s*(-?\d+)/)
    if (match) {
      pointerX = Number(match[1])
      pointerY = Number(match[2])
    }
  }

  function dispatchWindowAction(action) {
    var address = root.windowAddress
    if (!/^[0-9a-fA-Fx]+$/.test(address)) return
    if (action === "minimize") {
      Hyprland.dispatch("hl.dsp.window.move({ workspace = \"special:minimized\", follow = false, window = \"address:" + address + "\" })")
    }
    else if (action === "maximize") {
      Hyprland.dispatch("hl.dsp.window.fullscreen({ mode = \"maximized\", action = \"toggle\", window = \"address:" + address + "\" })")
    }
  }

  function setLocalPinned(enabled) {
    alwaysVisible = enabled
    pinnedWindow = enabled ? activeWindow : null
    controlsShown = pinnedVisible || pointerInTrigger || pointerInCard
    if (enabled) hideTimer.stop()
  }

  Process {
    id: cursorProcess
    command: ["hyprctl", "-j", "cursorpos"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.parseCursor(text)
    }
  }

  Timer {
    id: cursorTimer
    running: true
    repeat: true
    interval: 70
    onTriggered: if (!cursorProcess.running) cursorProcess.running = true
  }

  Component.onCompleted: cursorProcess.running = true

  Timer {
    interval: 0
    repeat: false
    running: true
    onTriggered: {
      if (root.globalAlwaysVisible && root.activeWindow) {
        root.pinnedWindow = root.activeWindow
        root.alwaysVisible = true
        root.controlsShown = true
      }
      else if (root.eligible && (root.pointerInTrigger || root.pointerInCard)) {
        showTimer.restart()
      }
    }
  }

  Timer {
    id: hideTimer
    interval: 180
    repeat: false
    onTriggered: root.controlsShown = false
  }

  Timer {
    id: showTimer
    interval: 35
    repeat: false
    onTriggered: if (root.eligible && (root.pointerInTrigger || root.pointerInCard)) root.controlsShown = true
  }

  onPointerInTriggerChanged: {
    if (pointerInTrigger && eligible) controlsShown = true
    else if (!pointerInCard && !pinnedVisible) hideTimer.restart()
  }
  onPointerInCardChanged: {
    if (pointerInCard && eligible) { hideTimer.stop(); controlsShown = true }
    else if (!pointerInTrigger && !pinnedVisible) hideTimer.restart()
  }
  function syncHoverVisibility() {
    if (!eligible) return
    if (pinnedVisible) {
      hideTimer.stop()
      controlsShown = true
    }
    else if (pointerInTrigger || pointerInCard) {
      hideTimer.stop()
      controlsShown = true
    }
    else if (!pointerInCard) hideTimer.restart()
  }
  onPointerXChanged: syncHoverVisibility()
  onPointerYChanged: syncHoverVisibility()
  onAlwaysVisibleChanged: {
    if (pinnedVisible && eligible) {
      hideTimer.stop()
      controlsShown = true
    }
    else if (!pinnedVisible && !pointerInTrigger && !pointerInCard) hideTimer.restart()
  }
  onEligibleChanged: {
    if (!eligible && !pinnedVisible) { controlsShown = false; hideTimer.stop() }
    else if (eligible && (pinnedVisible || pointerInTrigger || pointerInCard)) controlsShown = true
  }
  onActiveWindowChanged: {
    if (globalAlwaysVisible && !pinnedWindow) {
      pinnedWindow = activeWindow
      alwaysVisible = true
    }
    if (pinnedVisible) {
      controlsShown = true
      hideTimer.stop()
    }
    else if (eligible && (pointerInTrigger || pointerInCard)) showTimer.restart()
    else {
      controlsShown = false
      hideTimer.stop()
    }
  }
  onShownWindowChanged: if (pinnedVisible) { controlsShown = true; hideTimer.stop() }

  OverlayWindow {
    id: panel
    screen: root.targetScreen
    shown: true
    shownLayer: WlrLayer.Top
    shownKeyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "jbenner-window-hover-controls"
    mask: Region { item: root.controlsShown ? card : null }

    Rectangle {
      id: card
      x: root.cardX
      y: root.cardY
      width: root.controlWidth
      height: root.controlHeight
      visible: root.controlsShown
      color: root.shownWindowFocused
        ? Util.alpha(Commons.Color.popups.border, 0.90)
        : Util.alpha("#606060", 0.90)
      border.color: root.shownWindowFocused
        ? Commons.Color.popups.border
        : "#606060"
      border.width: Math.max(1, Style.space(1))
      radius: Style.cornerRadius
      opacity: root.controlsShown ? 1 : 0

      Behavior on opacity {
        NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
      }
      Behavior on width {
        NumberAnimation {
          duration: Style.duration(180)
          easing.type: Easing.Bezier
          easing.bezierCurve: Style.easeOut
        }
      }
      Behavior on x {
        NumberAnimation {
          duration: Style.duration(180)
          easing.type: Easing.Bezier
          easing.bezierCurve: Style.easeOut
        }
      }
      Behavior on y {
        NumberAnimation {
          duration: Style.duration(180)
          easing.type: Easing.Bezier
          easing.bezierCurve: Style.easeOut
        }
      }

      Text {
        id: titleText
        x: Style.space(8)
        width: parent.width - controls.width - Style.space(18)
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: root.title
        color: "#000000"
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        elide: Text.ElideRight
      }

      Row {
        id: controls
        z: 1
        anchors.right: parent.right
        anchors.rightMargin: Style.space(3)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(1)

        Repeater {
          model: [
            { glyph: "\u{F0403}", label: "Pin", action: "pin" },
            { glyph: "\u{F0041}", label: "Move", action: "move" },
            { glyph: "\u{F084E}", label: "Width", action: "width" },
            { glyph: "−", label: "Minimize", action: "minimize" },
            { glyph: "□", label: "Maximize", action: "maximize" },
            { glyph: "×", label: "Close", action: "close" }
          ]

          delegate: Rectangle {
            required property var modelData
            width: Style.space(20)
            height: Style.space(20)
            radius: Style.cornerRadius
            color: modelData.action === "pin"
              ? Util.alpha(Commons.Color.popups.text, root.pinnedVisible ? 0.38 : 0.22)
              : buttonMouse.containsMouse
                ? Util.alpha(Commons.Color.popups.text, 0.16)
                : "transparent"

            Text {
              anchors.centerIn: parent
              visible: true
              textFormat: Text.PlainText
              text: modelData.action === "pin"
                ? (root.pinnedVisible ? "\u{F0403}" : "\u{F0404}")
                : modelData.action === "width"
                  ? (root.fillWindowWidth ? "\u{F084C}" : "\u{F084E}")
                : modelData.glyph
              color: "#000000"
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }

            MouseArea {
              id: buttonMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (modelData.action === "pin") {
                  root.setLocalPinned(!root.alwaysVisible)
                  return
                }
                if (modelData.action === "move") {
                  root.cornerIndex = (root.cornerIndex + 1) % 4
                  root.controlsShown = true
                  hideTimer.stop()
                  return
                }
                if (modelData.action === "width") {
                  root.fillWindowWidth = !root.fillWindowWidth
                  root.controlsShown = true
                  hideTimer.stop()
                  return
                }
                if (!root.windowHandle) return
                if (modelData.action === "close") root.windowHandle.close()
                else if (modelData.action === "minimize" || modelData.action === "maximize") root.dispatchWindowAction(modelData.action)
                root.controlsShown = false
              }
              onDoubleClicked: {
                if (modelData.action !== "pin") return
                root.globalAlwaysVisible = !root.globalAlwaysVisible
                root.alwaysVisible = root.globalAlwaysVisible
                root.pinnedWindow = root.globalAlwaysVisible ? root.activeWindow : null
                root.controlsShown = root.pinnedVisible
                hideTimer.stop()
              }
            }
          }
        }
      }

      MouseArea {
        id: toggleModeArea
        z: 0
        x: 0
        y: 0
        width: parent.width - controls.width - Style.space(8)
        height: parent.height
        acceptedButtons: Qt.LeftButton
        onClicked: {
          root.setLocalPinned(!root.alwaysVisible)
        }
      }
    }
  }
}
