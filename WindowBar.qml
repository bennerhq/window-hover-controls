import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root
  property var targetWindow: null
  property var settingsOwner: null
  property int pointerX: -1
  property int pointerY: -1
  property bool alwaysVisible: false
  property var pinnedWindow: null

  readonly property var windowHandle: targetWindow ? targetWindow.wayland : null
  readonly property var windowIpc: targetWindow ? targetWindow.lastIpcObject : null
  readonly property var monitor: targetWindow && targetWindow.monitor ? targetWindow.monitor : Hyprland.focusedMonitor
  readonly property var monitorIpc: monitor ? monitor.lastIpcObject : null
  readonly property string title: targetWindow
    ? String(targetWindow.title || targetWindow.appId || "Window").slice(0, 180) : ""
  readonly property bool globalPinned: settingsOwner ? settingsOwner.globalAlwaysVisible : false
  readonly property bool outsideFrame: settingsOwner ? settingsOwner.outsideFrame : false
  readonly property bool pinnedVisible: alwaysVisible || globalPinned
  readonly property bool focused: !!targetWindow && !!targetWindow.activated
  readonly property int triggerSize: Style.space(36)
  readonly property int controlHeight: Style.space(24)
  readonly property int controlsWidth: Style.space(20) * 7 + Style.space(1) * 6 + Style.space(3)
  readonly property int compactWidth: Math.max(controlsWidth + Style.space(48), Math.min(Style.space(480), Math.ceil(titleMetrics.advanceWidth) + controlsWidth + Style.space(20)))
  readonly property int windowX: windowIpc && windowIpc.at ? Number(windowIpc.at[0]) : -100000
  readonly property int windowY: windowIpc && windowIpc.at ? Number(windowIpc.at[1]) : -100000
  readonly property int windowWidth: windowIpc && windowIpc.size ? Number(windowIpc.size[0]) : 0
  readonly property int windowHeight: windowIpc && windowIpc.size ? Number(windowIpc.size[1]) : 0
  readonly property int monitorX: monitorIpc ? Number(monitorIpc.x || 0) : 0
  readonly property int monitorY: monitorIpc ? Number(monitorIpc.y || 0) : 0
  readonly property bool rightCorner: settingsOwner && (settingsOwner.cornerIndex === 1 || settingsOwner.cornerIndex === 2)
  readonly property bool bottomCorner: settingsOwner && (settingsOwner.cornerIndex === 2 || settingsOwner.cornerIndex === 3)
  readonly property int frameInset: Style.space(4)
  readonly property int controlWidth: settingsOwner && settingsOwner.fillWindowWidth && windowWidth > 0
    ? Math.max(compactWidth, windowWidth - Style.space(8)) : compactWidth
  readonly property int cardX: windowX - monitorX + (rightCorner ? windowWidth - controlWidth - Style.space(4) : Style.space(4))
  readonly property int cardY: windowY - monitorY + (
    root.outsideFrame
      ? (bottomCorner ? windowHeight + frameInset : -controlHeight - frameInset)
      : (bottomCorner ? windowHeight - controlHeight - frameInset : frameInset)
  )
  readonly property int triggerX: windowX + (rightCorner ? windowWidth - triggerSize : 0)
  readonly property int triggerY: windowY + (bottomCorner ? windowHeight - triggerSize : 0)
  readonly property bool inTrigger: pointerX >= triggerX && pointerX < triggerX + triggerSize && pointerY >= triggerY && pointerY < triggerY + triggerSize
  readonly property bool inCard: pointerX >= cardX + monitorX && pointerX < cardX + monitorX + controlWidth && pointerY >= cardY + monitorY && pointerY < cardY + monitorY + controlHeight
  readonly property bool eligible: !!windowHandle && title !== "" && windowWidth > 0 && windowHeight > 0 && !windowHandle.fullscreen && !windowHandle.minimized
  readonly property var targetScreen: {
    var name = monitor ? monitor.name : ""
    for (var i = 0; i < Quickshell.screens.length; i++) if (Quickshell.screens[i].name === name) return Quickshell.screens[i]
    return Quickshell.screens.length ? Quickshell.screens[0] : null
  }

  TextMetrics { id: titleMetrics; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; text: root.title }

  function setPinned(value) {
    alwaysVisible = value
    pinnedWindow = value ? targetWindow : null
    controlsShown = pinnedVisible || inTrigger || inCard
    if (value) hideTimer.stop()
  }
  function moveCorner() {
    if (settingsOwner) settingsOwner.cornerIndex = (settingsOwner.cornerIndex + 1) % 4
    controlsShown = true
    hideTimer.stop()
  }
  function toggleWidth() {
    if (settingsOwner) settingsOwner.fillWindowWidth = !settingsOwner.fillWindowWidth
    controlsShown = true
    hideTimer.stop()
  }
  function toggleFramePosition() {
    if (settingsOwner) settingsOwner.outsideFrame = !settingsOwner.outsideFrame
    controlsShown = true
    hideTimer.stop()
  }
  function windowAction(action) {
    var address = windowIpc && windowIpc.address ? String(windowIpc.address) : String(targetWindow.address || "")
    if (!/^[0-9a-fA-Fx]+$/.test(address)) return
    if (action === "minimize") Hyprland.dispatch("hl.dsp.window.move({ workspace = \"special:minimized\", follow = false, window = \"address:" + address + "\" })")
    else if (action === "maximize") Hyprland.dispatch("hl.dsp.window.fullscreen({ mode = \"maximized\", action = \"toggle\", window = \"address:" + address + "\" })")
  }

  property bool controlsShown: false
  Timer { id: hideTimer; interval: 180; onTriggered: root.controlsShown = false }
  onInTriggerChanged: syncVisibility()
  onInCardChanged: syncVisibility()
  onPointerXChanged: syncVisibility()
  onPointerYChanged: syncVisibility()
  onEligibleChanged: syncVisibility()
  onFocusedChanged: syncVisibility()
  function syncVisibility() {
    if (!eligible || !focused) {
      hideTimer.stop()
      controlsShown = false
      return
    }
    if (pinnedVisible || inTrigger || inCard) { hideTimer.stop(); controlsShown = true }
    else if (!inCard) hideTimer.restart()
  }

  OverlayWindow {
    screen: root.targetScreen
    shown: root.eligible && root.controlsShown
    shownLayer: WlrLayer.Top
    shownKeyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "jbenner-window-hover-controls"
    mask: Region { item: root.controlsShown ? card : null }

    Rectangle {
      id: card
      x: root.cardX; y: root.cardY; width: root.controlWidth; height: root.controlHeight
      visible: root.controlsShown
      color: root.focused ? Util.alpha(Commons.Color.popups.border, 0.90) : Util.alpha("#606060", 0.90)
      border.color: root.focused ? Commons.Color.popups.border : "#606060"
      border.width: Math.max(1, Style.space(1)); radius: Style.cornerRadius
      Behavior on x { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
      Behavior on y { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
      Behavior on width { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }

      Text { x: Style.space(8); width: parent.width - controls.width - Style.space(18); anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: root.title; color: "#000000"; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; elide: Text.ElideRight }
      Row {
        id: controls; z: 1; anchors.right: parent.right; anchors.rightMargin: Style.space(3); anchors.verticalCenter: parent.verticalCenter; spacing: Style.space(1)
        Repeater {
          model: [
            { glyph: "\u{F0403}", action: "pin" }, { glyph: "\u{F0041}", action: "move" }, { glyph: "\u{F084E}", action: "width" },
            { glyph: "\u{F0616}", action: "frame" }, { glyph: "−", action: "minimize" }, { glyph: "□", action: "maximize" }, { glyph: "×", action: "close" }
          ]
          delegate: Rectangle {
            required property var modelData
            width: Style.space(20); height: Style.space(20); radius: Style.cornerRadius
            color: button.containsMouse ? Util.alpha(Commons.Color.popups.text, 0.16) : "transparent"
            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: modelData.action === "pin" ? (root.pinnedVisible ? "\u{F0403}" : "\u{F0404}") : modelData.action === "width" ? (settingsOwner && settingsOwner.fillWindowWidth ? "\u{F084C}" : "\u{F084E}") : modelData.action === "frame" ? (root.outsideFrame ? "\u{F0615}" : "\u{F0616}") : modelData.glyph; color: "#000000"; font.family: Style.font.family; font.pixelSize: Style.font.body }
            MouseArea {
              id: button; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (modelData.action === "pin") root.setPinned(!root.alwaysVisible)
                else if (modelData.action === "move") root.moveCorner()
                else if (modelData.action === "width") root.toggleWidth()
                else if (modelData.action === "frame") root.toggleFramePosition()
                else { if (modelData.action === "close") root.windowHandle.close(); else root.windowAction(modelData.action); root.controlsShown = false }
              }
              onDoubleClicked: if (modelData.action === "pin" && settingsOwner) { settingsOwner.globalAlwaysVisible = !settingsOwner.globalAlwaysVisible; root.alwaysVisible = settingsOwner.globalAlwaysVisible; root.pinnedWindow = settingsOwner.globalAlwaysVisible ? root.targetWindow : null; root.controlsShown = root.pinnedVisible }
            }
          }
        }
      }
      MouseArea { z: 0; width: parent.width - controls.width - Style.space(8); height: parent.height; onClicked: root.setPinned(!root.alwaysVisible) }
    }
  }
}
