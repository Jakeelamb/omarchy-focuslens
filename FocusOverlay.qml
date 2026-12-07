import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "FocusLensModel.js" as Model

PanelWindow {
  id: window

  required property var service

  property bool remapping: false
  property bool closeRecoveryAttempted: false
  property bool draggingAperture: false
  property string activeHandle: ""
  property real dragOriginX: 0
  property real dragOriginY: 0
  property var dragStartRect: ({ x: 0, y: 0, width: 960, height: 156 })
  property bool drawingBox: false
  property real drawStartX: 0
  property real drawStartY: 0
  property real veilOpacityFactor: 0

  readonly property bool shown: !!service && service.active
  readonly property bool adjusting: !!service && service.active && service.adjusting
  readonly property bool isBand: !!service && service.mode === "band"
  readonly property bool handlesVisible: shown && !adjusting && !!service && service.showGrip
  readonly property string layerNamespace: (!!service && service.blurEnabled)
    ? "omarchy-focuslens-blur"
    : "omarchy-focuslens-plain"

  function isRealScreen(candidate) {
    return !!candidate && !!candidate.name && candidate.name !== "FALLBACK"
      && candidate.width > 0 && candidate.height > 0
  }

  readonly property bool hasLiveScreen: {
    for (var i = 0; i < Quickshell.screens.length; i++) {
      if (isRealScreen(Quickshell.screens[i])) return true
    }
    return false
  }

  readonly property var activeMonitor: {
    var candidate = screen
    if (!candidate) return Hyprland.focusedMonitor
    var monitors = Hyprland.monitors.values
    for (var i = 0; i < monitors.length; i++) {
      if (monitors[i].name === candidate.name) return monitors[i]
    }
    return Hyprland.focusedMonitor
  }

  readonly property real surfaceW: width > 1 ? width : (screen && screen.width > 0 ? screen.width : 1920)
  readonly property real surfaceH: height > 1 ? height : (screen && screen.height > 0 ? screen.height : 1080)

  readonly property real targetX: isBand ? 0 : (service ? service.apertureX : 240)
  readonly property real targetY: service ? service.apertureY : 340
  readonly property real targetW: isBand ? surfaceW : (service ? service.apertureWidth : 960)
  readonly property real targetH: service ? service.apertureHeight : 156

  property real animX: targetX
  property real animY: targetY
  property real animW: targetW
  property real animH: targetH

  readonly property bool needsMotion: window.shown
    && !window.draggingAperture
    && !Style.reduceMotion
    && window.veilOpacityFactor > 0.01
    && (Math.abs(targetX - animX) > 0.15
      || Math.abs(targetY - animY) > 0.15
      || Math.abs(targetW - animW) > 0.15
      || Math.abs(targetH - animH) > 0.15)

  function snapAnimToTargets() {
    animX = targetX
    animY = targetY
    animW = targetW
    animH = targetH
  }

  onTargetXChanged: if (window.draggingAperture || Style.reduceMotion || window.veilOpacityFactor <= 0.01) animX = targetX
  onTargetYChanged: if (window.draggingAperture || Style.reduceMotion || window.veilOpacityFactor <= 0.01) animY = targetY
  onTargetWChanged: if (window.draggingAperture || Style.reduceMotion || window.veilOpacityFactor <= 0.01) animW = targetW
  onTargetHChanged: if (window.draggingAperture || Style.reduceMotion || window.veilOpacityFactor <= 0.01) animH = targetH

  FrameAnimation {
    running: window.needsMotion
    onTriggered: {
      var dt = frameTime > 0 ? frameTime : 0.0083
      window.animX = Model.dampStep(window.animX, window.targetX, dt, 18.0)
      window.animY = Model.dampStep(window.animY, window.targetY, dt, 13.5)
      window.animW = Model.dampStep(window.animW, window.targetW, dt, 18.0)
      window.animH = Model.dampStep(window.animH, window.targetH, dt, 18.0)
    }
  }

  function syncSurfaceMetrics() {
    if (!service || width <= 1 || height <= 1) return
    var mon = activeMonitor
    var mx = mon && mon.x !== undefined ? mon.x : 0
    var my = mon && mon.y !== undefined ? mon.y : 0
    service.updateScreenBounds(width, height, mx, my)
  }

  function remapForLayerRule() {
    if (!shown) return
    remapping = true
    Qt.callLater(function() { window.remapping = false })
  }

  function beginReadingHandleDrag(handleName, sourceItem, mouseX, mouseY) {
    if (!service) return
    service.rememberPrevious()
    var pt = sourceItem.mapToItem(window.contentItem, mouseX, mouseY)
    activeHandle = handleName
    dragOriginX = pt.x
    dragOriginY = pt.y
    dragStartRect = service.currentRect()
    draggingAperture = true
  }

  function updateReadingHandleDrag(sourceItem, mouseX, mouseY) {
    if (!draggingAperture || !service) return
    var pt = sourceItem.mapToItem(window.contentItem, mouseX, mouseY)
    var next = Model.applyHandleDrag(
      dragStartRect,
      activeHandle,
      pt.x - dragOriginX,
      pt.y - dragOriginY,
      isBand,
      surfaceW,
      surfaceH
    )
    service.applyRect(next, false)
  }

  function finishReadingHandleDrag() {
    if (!draggingAperture) return
    draggingAperture = false
    activeHandle = ""
    if (service) service.commitLayoutChange()
  }

  onWidthChanged: syncSurfaceMetrics()
  onHeightChanged: syncSurfaceMetrics()
  onActiveMonitorChanged: syncSurfaceMetrics()

  onShownChanged: {
    if (shown) {
      closeTimer.stop()
      closeRecoveryAttempted = false
      animX = targetX
      animY = targetY
      animW = targetW
      animH = targetH
      Hyprland.refreshMonitors()
      syncSurfaceMetrics()
      Qt.callLater(function() { window.veilOpacityFactor = 1 })
    } else {
      draggingAperture = false
      drawingBox = false
      activeHandle = ""
      veilOpacityFactor = 0
      closeTimer.restart()
    }
  }

  onLayerNamespaceChanged: {
    if (shown && visible) remapForLayerRule()
  }

  onClosed: {
    if (shown && !remapping && !closeRecoveryAttempted) {
      closeRecoveryAttempted = true
      remapForLayerRule()
    }
  }

  Timer {
    id: closeTimer
    interval: Math.max(16, Style.duration(130))
    repeat: false
  }

  visible: (shown || closeTimer.running) && !remapping && hasLiveScreen
  anchors { top: true; left: true; bottom: true; right: true }
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: layerNamespace
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: adjusting ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  mask: Region {
    item: (window.adjusting || window.draggingAperture)
      ? fullMask
      : (window.handlesVisible ? topHandle : emptyMask)

    Region { item: !window.adjusting && !window.draggingAperture && window.handlesVisible ? bottomHandle : null }
    Region { item: !window.adjusting && !window.draggingAperture && window.handlesVisible && !window.isBand ? leftHandle : null }
    Region { item: !window.adjusting && !window.draggingAperture && window.handlesVisible && !window.isBand ? rightHandle : null }
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  Item {
    id: emptyMask
    width: 0
    height: 0
  }

  Item {
    id: fullMask
    anchors.fill: parent
  }

  ShaderEffect {
    id: veilShader
    anchors.fill: parent
    fragmentShader: Qt.resolvedUrl("shaders/veil.frag.qsb")
    opacity: window.veilOpacityFactor

    property real cornerRadius: window.service ? window.service.cornerRadius : 16
    property real feather: window.service ? window.service.feather : 32
    property real dimOpacity: window.service ? window.service.dimOpacity : 0.64
    property vector4d aperture: Qt.vector4d(window.animX, window.animY, window.animW, window.animH)
    property color veilColor: Qt.rgba(0.035, 0.04, 0.052, 1.0)
    property vector2d surfaceSize: Qt.vector2d(Math.max(1, width), Math.max(1, height))
    property real rimStrength: window.adjusting ? 0.30 : (window.draggingAperture ? 0.24 : 0.11)
    property real bandMode: window.isBand ? 1.0 : 0.0

    Behavior on opacity {
      NumberAnimation {
        duration: Style.duration(window.shown ? 180 : 120)
        easing.type: Easing.OutCubic
      }
    }

    Behavior on bandMode {
      NumberAnimation {
        duration: Style.duration(180)
        easing.type: Easing.OutCubic
      }
    }

    Behavior on dimOpacity {
      NumberAnimation {
        duration: Style.duration(140)
        easing.type: Easing.OutCubic
      }
    }

    Behavior on feather {
      NumberAnimation {
        duration: Style.duration(140)
        easing.type: Easing.OutCubic
      }
    }

    Behavior on rimStrength {
      NumberAnimation {
        duration: Style.duration(140)
        easing.type: Easing.OutCubic
      }
    }
  }

  readonly property var edgeHandles: Model.edgeHandlesGeometry(
    { x: animX, y: animY, width: animW, height: animH },
    isBand,
    surfaceW,
    surfaceH,
    Style.space(22),
    Style.space(58),
    Style.space(86)
  )

  Item {
    id: topHandle
    visible: window.handlesVisible
    x: window.edgeHandles.top.x
    y: window.edgeHandles.top.y
    width: window.edgeHandles.top.width
    height: window.edgeHandles.top.height

    property bool dragged: false
    readonly property bool hovered: topMoveMouse.containsMouse || topMoveMouse.pressed || closePillMouse.containsMouse

    Rectangle {
      anchors.centerIn: parent
      width: topHandle.hovered ? parent.width : Style.space(42)
      height: topHandle.hovered ? Style.space(20) : Style.space(4)
      radius: height / 2
      color: topHandle.hovered ? Qt.rgba(0.09, 0.095, 0.11, 0.86) : Qt.rgba(1, 1, 1, 0.28)
      border.width: 1
      border.color: topHandle.hovered ? Qt.rgba(1, 1, 1, 0.20) : Qt.rgba(0, 0, 0, 0.20)

      Behavior on width { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
      Behavior on height { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
      Behavior on color { ColorAnimation { duration: Style.duration(140) } }

      Row {
        anchors.centerIn: parent
        spacing: Style.space(8)
        opacity: topHandle.hovered ? 1 : 0
        visible: opacity > 0.05

        Behavior on opacity { NumberAnimation { duration: Style.duration(110) } }

        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: Style.space(24)
          height: Style.space(3)
          radius: height / 2
          color: Qt.rgba(1, 1, 1, topMoveMouse.pressed ? 0.95 : 0.72)
        }

        Rectangle {
          width: 1
          height: Style.space(10)
          anchors.verticalCenter: parent.verticalCenter
          color: Qt.rgba(1, 1, 1, 0.18)
        }

        Text {
          textFormat: Text.PlainText
          anchors.verticalCenter: parent.verticalCenter
          text: "×"
          color: closePillMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.98) : Qt.rgba(1, 1, 1, 0.70)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          font.bold: true
        }
      }
    }

    MouseArea {
      id: topMoveMouse
      anchors.left: parent.left
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      width: parent.width - Style.space(26)
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

      onPressed: function(mouse) {
        if (mouse.button !== Qt.LeftButton) return
        topHandle.dragged = false
        window.beginReadingHandleDrag("move", topMoveMouse, mouse.x, mouse.y)
      }

      onPositionChanged: function(mouse) {
        if (!window.draggingAperture) return
        var pt = topMoveMouse.mapToItem(window.contentItem, mouse.x, mouse.y)
        if (Math.abs(pt.x - window.dragOriginX) > 3 || Math.abs(pt.y - window.dragOriginY) > 3)
          topHandle.dragged = true
        if (topHandle.dragged) window.updateReadingHandleDrag(topMoveMouse, mouse.x, mouse.y)
      }

      onReleased: function(mouse) {
        if (!window.service) return
        if (mouse.button === Qt.RightButton) {
          window.service.setAdjusting(true)
          return
        }
        window.finishReadingHandleDrag()
        if (!topHandle.dragged) window.service.setAdjusting(true)
      }

      onDoubleClicked: {
        window.draggingAperture = false
        if (window.service) window.service.setActive(false)
      }

      onWheel: function(wheel) {
        if (!window.service || wheel.angleDelta.y === 0) return
        if (wheel.modifiers & Qt.ShiftModifier) {
          window.service.resizeByDelta(0, wheel.angleDelta.y > 0 ? window.service.lineHeight : -window.service.lineHeight)
        } else {
          window.service.nudge(0, wheel.angleDelta.y > 0 ? -48 : 48)
        }
      }
    }

    MouseArea {
      id: closePillMouse
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      width: Style.space(26)
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: if (window.service) window.service.setActive(false)
    }
  }

  Item {
    id: bottomHandle
    visible: window.handlesVisible
    x: window.edgeHandles.bottom.x
    y: window.edgeHandles.bottom.y
    width: window.edgeHandles.bottom.width
    height: window.edgeHandles.bottom.height

    Rectangle {
      anchors.centerIn: parent
      width: bottomMouse.containsMouse || bottomMouse.pressed ? Style.space(44) : Style.space(32)
      height: bottomMouse.containsMouse || bottomMouse.pressed ? Style.space(5) : Style.space(3)
      radius: height / 2
      color: Qt.rgba(1, 1, 1, bottomMouse.pressed ? 0.92 : (bottomMouse.containsMouse ? 0.82 : 0.24))
      border.width: 1
      border.color: Qt.rgba(0, 0, 0, bottomMouse.containsMouse ? 0.32 : 0.18)

      Behavior on width { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
      Behavior on height { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
      Behavior on color { ColorAnimation { duration: Style.duration(120) } }
    }

    MouseArea {
      id: bottomMouse
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      cursorShape: Qt.SizeVerCursor

      onPressed: function(mouse) {
        if (mouse.button !== Qt.LeftButton) return
        window.beginReadingHandleDrag("s", bottomHandle, mouse.x, mouse.y)
      }
      onPositionChanged: function(mouse) { window.updateReadingHandleDrag(bottomHandle, mouse.x, mouse.y) }
      onReleased: function(mouse) {
        if (mouse.button === Qt.RightButton && window.service) {
          window.service.setAdjusting(true)
          return
        }
        window.finishReadingHandleDrag()
      }
      onWheel: function(wheel) {
        if (!window.service || wheel.angleDelta.y === 0) return
        window.service.resizeByDelta(0, wheel.angleDelta.y > 0 ? window.service.lineHeight : -window.service.lineHeight)
      }
    }
  }

  Item {
    id: leftHandle
    visible: window.handlesVisible && !window.isBand
    x: window.edgeHandles.left.x
    y: window.edgeHandles.left.y
    width: window.edgeHandles.left.width
    height: window.edgeHandles.left.height

    Rectangle {
      anchors.centerIn: parent
      width: leftMouse.containsMouse || leftMouse.pressed ? Style.space(5) : Style.space(3)
      height: leftMouse.containsMouse || leftMouse.pressed ? Style.space(40) : Style.space(28)
      radius: width / 2
      color: Qt.rgba(1, 1, 1, leftMouse.pressed ? 0.92 : (leftMouse.containsMouse ? 0.82 : 0.24))
      border.width: 1
      border.color: Qt.rgba(0, 0, 0, leftMouse.containsMouse ? 0.32 : 0.18)

      Behavior on width { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
      Behavior on height { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
      Behavior on color { ColorAnimation { duration: Style.duration(120) } }
    }

    MouseArea {
      id: leftMouse
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      cursorShape: Qt.SizeHorCursor

      onPressed: function(mouse) {
        if (mouse.button !== Qt.LeftButton) return
        window.beginReadingHandleDrag("w", leftHandle, mouse.x, mouse.y)
      }
      onPositionChanged: function(mouse) { window.updateReadingHandleDrag(leftHandle, mouse.x, mouse.y) }
      onReleased: function(mouse) {
        if (mouse.button === Qt.RightButton && window.service) {
          window.service.setAdjusting(true)
          return
        }
        window.finishReadingHandleDrag()
      }
      onWheel: function(wheel) {
        if (!window.service || wheel.angleDelta.y === 0) return
        window.service.nudge(0, wheel.angleDelta.y > 0 ? -48 : 48)
      }
    }
  }

  Item {
    id: rightHandle
    visible: window.handlesVisible && !window.isBand
    x: window.edgeHandles.right.x
    y: window.edgeHandles.right.y
    width: window.edgeHandles.right.width
    height: window.edgeHandles.right.height

    Rectangle {
      anchors.centerIn: parent
      width: rightMouse.containsMouse || rightMouse.pressed ? Style.space(5) : Style.space(3)
      height: rightMouse.containsMouse || rightMouse.pressed ? Style.space(40) : Style.space(28)
      radius: width / 2
      color: Qt.rgba(1, 1, 1, rightMouse.pressed ? 0.92 : (rightMouse.containsMouse ? 0.82 : 0.24))
      border.width: 1
      border.color: Qt.rgba(0, 0, 0, rightMouse.containsMouse ? 0.32 : 0.18)

      Behavior on width { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
      Behavior on height { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
      Behavior on color { ColorAnimation { duration: Style.duration(120) } }
    }

    MouseArea {
      id: rightMouse
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      cursorShape: Qt.SizeHorCursor

      onPressed: function(mouse) {
        if (mouse.button !== Qt.LeftButton) return
        window.beginReadingHandleDrag("e", rightHandle, mouse.x, mouse.y)
      }
      onPositionChanged: function(mouse) { window.updateReadingHandleDrag(rightHandle, mouse.x, mouse.y) }
      onReleased: function(mouse) {
        if (mouse.button === Qt.RightButton && window.service) {
          window.service.setAdjusting(true)
          return
        }
        window.finishReadingHandleDrag()
      }
      onWheel: function(wheel) {
        if (!window.service || wheel.angleDelta.y === 0) return
        window.service.nudge(0, wheel.angleDelta.y > 0 ? -48 : 48)
      }
    }
  }

  Item {
    id: adjustSurface
    anchors.fill: parent
    visible: window.adjusting
    focus: window.adjusting

    function beginDrag(handleName, item, mouseX, mouseY) {
      if (!window.service) return
      window.service.rememberPrevious()
      var pt = item.mapToItem(adjustSurface, mouseX, mouseY)
      window.activeHandle = handleName
      window.dragOriginX = pt.x
      window.dragOriginY = pt.y
      window.dragStartRect = window.service.currentRect()
      window.draggingAperture = true
    }

    function updateDrag(item, mouseX, mouseY) {
      if (!window.draggingAperture || !window.service) return
      var pt = item.mapToItem(adjustSurface, mouseX, mouseY)
      var next = Model.applyHandleDrag(
        window.dragStartRect,
        window.activeHandle,
        pt.x - window.dragOriginX,
        pt.y - window.dragOriginY,
        window.isBand,
        window.surfaceW,
        window.surfaceH
      )
      window.service.applyRect(next, false)
    }

    function endDrag() {
      if (!window.draggingAperture) return
      window.draggingAperture = false
      window.activeHandle = ""
      if (window.service) window.service.commitLayoutChange()
    }

    Keys.onPressed: function(event) {
      if (!window.service) return
      var shift = (event.modifiers & Qt.ShiftModifier) !== 0
      var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
      var step = ctrl ? 4 : 24
      var vStep = ctrl ? 4 : window.service.lineHeight

      if (event.key === Qt.Key_Escape || event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
        window.service.setAdjusting(false)
        event.accepted = true
      } else if (event.key === Qt.Key_Q) {
        window.service.setActive(false)
        event.accepted = true
      } else if (event.key === Qt.Key_Z) {
        window.service.restorePrevious()
        event.accepted = true
      } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
        if (shift) window.service.resizeByDelta(0, -vStep)
        else window.service.nudge(0, -vStep)
        event.accepted = true
      } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
        if (shift) window.service.resizeByDelta(0, vStep)
        else window.service.nudge(0, vStep)
        event.accepted = true
      } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
        if (shift) window.service.resizeByDelta(-step * 2, 0)
        else window.service.nudge(-step, 0)
        event.accepted = true
      } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
        if (shift) window.service.resizeByDelta(step * 2, 0)
        else window.service.nudge(step, 0)
        event.accepted = true
      } else if (event.key === Qt.Key_1) {
        window.service.setLines(3)
        event.accepted = true
      } else if (event.key === Qt.Key_2) {
        window.service.setLines(5)
        event.accepted = true
      } else if (event.key === Qt.Key_3) {
        window.service.setLines(8)
        event.accepted = true
      } else if (event.key === Qt.Key_4) {
        window.service.setLines(12)
        event.accepted = true
      } else if (event.key === Qt.Key_S) {
        window.service.snapToActiveWindow()
        event.accepted = true
      } else if (event.key === Qt.Key_B) {
        window.service.setMode(window.isBand ? "box" : "band")
        event.accepted = true
      } else if (event.key === Qt.Key_F) {
        window.service.setFollowCursor(!window.service.followCursor)
        event.accepted = true
      } else if (event.key === Qt.Key_G) {
        window.service.setBlurEnabled(!window.service.blurEnabled)
        event.accepted = true
      } else if (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal) {
        window.service.setDimOpacity(window.service.dimOpacity + 0.05)
        event.accepted = true
      } else if (event.key === Qt.Key_Minus || event.key === Qt.Key_Underscore) {
        window.service.setDimOpacity(window.service.dimOpacity - 0.05)
        event.accepted = true
      }
    }

    MouseArea {
      id: backgroundDrawArea
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      cursorShape: Qt.CrossCursor

      property bool movedEnough: false

      onPressed: function(mouse) {
        if (mouse.button !== Qt.LeftButton) {
          if (window.service) window.service.setAdjusting(false)
          return
        }
        movedEnough = false
        window.drawStartX = mouse.x
        window.drawStartY = mouse.y
        window.drawingBox = true
      }

      onPositionChanged: function(mouse) {
        if (!window.drawingBox || !window.service) return
        if (!movedEnough && Model.isSubstantialDrag(window.drawStartX, window.drawStartY, mouse.x, mouse.y)) {
          movedEnough = true
          window.service.rememberPrevious()
          window.draggingAperture = true
          if (window.isBand) window.service.setMode("box")
        }
        if (!movedEnough) return
        var drawn = Model.rectFromDragPoints(
          window.drawStartX,
          window.drawStartY,
          mouse.x,
          mouse.y,
          window.surfaceW,
          window.surfaceH
        )
        window.service.applyRect(drawn, false)
      }

      onReleased: function(mouse) {
        if (mouse.button !== Qt.LeftButton) return
        window.drawingBox = false
        window.draggingAperture = false
        if (!window.service) return
        if (movedEnough) window.service.commitLayoutChange()
        window.service.setAdjusting(false)
      }

      onWheel: function(wheel) {
        if (!window.service || wheel.angleDelta.y === 0) return
        if (wheel.modifiers & Qt.ShiftModifier) {
          var dimStep = wheel.angleDelta.y > 0 ? 0.04 : -0.04
          window.service.setDimOpacity(window.service.dimOpacity + dimStep)
        } else {
          var delta = wheel.angleDelta.y > 0 ? window.service.lineHeight : -window.service.lineHeight
          window.service.resizeByDelta(0, delta)
        }
      }
    }

    Item {
      id: apertureFrame
      x: window.animX
      y: window.animY
      width: window.animW
      height: window.animH

      readonly property int edgeSize: Style.space(14)

      MouseArea {
        anchors.fill: parent
        cursorShape: window.draggingAperture && window.activeHandle === "move"
          ? Qt.ClosedHandCursor
          : Qt.OpenHandCursor
        onPressed: function(mouse) { adjustSurface.beginDrag("move", parent, mouse.x, mouse.y) }
        onPositionChanged: function(mouse) { adjustSurface.updateDrag(parent, mouse.x, mouse.y) }
        onReleased: adjustSurface.endDrag()
        onDoubleClicked: if (window.service) window.service.snapToActiveWindow()
        onWheel: function(wheel) {
          if (!window.service || wheel.angleDelta.y === 0) return
          if (wheel.modifiers & Qt.ShiftModifier) {
            window.service.setDimOpacity(window.service.dimOpacity + (wheel.angleDelta.y > 0 ? 0.04 : -0.04))
          } else {
            window.service.resizeByDelta(0, wheel.angleDelta.y > 0 ? window.service.lineHeight : -window.service.lineHeight)
          }
        }
      }

      MouseArea {
        id: northEdge
        x: window.isBand ? 0 : apertureFrame.edgeSize
        y: -apertureFrame.edgeSize / 2
        width: window.isBand ? parent.width : Math.max(0, parent.width - apertureFrame.edgeSize * 2)
        height: apertureFrame.edgeSize
        cursorShape: Qt.SizeVerCursor
        onPressed: function(mouse) { adjustSurface.beginDrag("n", northEdge, mouse.x, mouse.y) }
        onPositionChanged: function(mouse) { adjustSurface.updateDrag(northEdge, mouse.x, mouse.y) }
        onReleased: adjustSurface.endDrag()
      }

      MouseArea {
        id: southEdge
        x: window.isBand ? 0 : apertureFrame.edgeSize
        y: parent.height - apertureFrame.edgeSize / 2
        width: window.isBand ? parent.width : Math.max(0, parent.width - apertureFrame.edgeSize * 2)
        height: apertureFrame.edgeSize
        cursorShape: Qt.SizeVerCursor
        onPressed: function(mouse) { adjustSurface.beginDrag("s", southEdge, mouse.x, mouse.y) }
        onPositionChanged: function(mouse) { adjustSurface.updateDrag(southEdge, mouse.x, mouse.y) }
        onReleased: adjustSurface.endDrag()
      }

      MouseArea {
        id: westEdge
        visible: !window.isBand
        x: -apertureFrame.edgeSize / 2
        y: apertureFrame.edgeSize
        width: apertureFrame.edgeSize
        height: Math.max(0, parent.height - apertureFrame.edgeSize * 2)
        cursorShape: Qt.SizeHorCursor
        onPressed: function(mouse) { adjustSurface.beginDrag("w", westEdge, mouse.x, mouse.y) }
        onPositionChanged: function(mouse) { adjustSurface.updateDrag(westEdge, mouse.x, mouse.y) }
        onReleased: adjustSurface.endDrag()
      }

      MouseArea {
        id: eastEdge
        visible: !window.isBand
        x: parent.width - apertureFrame.edgeSize / 2
        y: apertureFrame.edgeSize
        width: apertureFrame.edgeSize
        height: Math.max(0, parent.height - apertureFrame.edgeSize * 2)
        cursorShape: Qt.SizeHorCursor
        onPressed: function(mouse) { adjustSurface.beginDrag("e", eastEdge, mouse.x, mouse.y) }
        onPositionChanged: function(mouse) { adjustSurface.updateDrag(eastEdge, mouse.x, mouse.y) }
        onReleased: adjustSurface.endDrag()
      }

      MouseArea {
        id: nwCorner
        visible: !window.isBand
        x: -apertureFrame.edgeSize / 2
        y: -apertureFrame.edgeSize / 2
        width: apertureFrame.edgeSize * 1.4
        height: apertureFrame.edgeSize * 1.4
        cursorShape: Qt.SizeFDiagCursor
        onPressed: function(mouse) { adjustSurface.beginDrag("nw", nwCorner, mouse.x, mouse.y) }
        onPositionChanged: function(mouse) { adjustSurface.updateDrag(nwCorner, mouse.x, mouse.y) }
        onReleased: adjustSurface.endDrag()
      }

      MouseArea {
        id: neCorner
        visible: !window.isBand
        x: parent.width - apertureFrame.edgeSize * 0.9
        y: -apertureFrame.edgeSize / 2
        width: apertureFrame.edgeSize * 1.4
        height: apertureFrame.edgeSize * 1.4
        cursorShape: Qt.SizeBDiagCursor
        onPressed: function(mouse) { adjustSurface.beginDrag("ne", neCorner, mouse.x, mouse.y) }
        onPositionChanged: function(mouse) { adjustSurface.updateDrag(neCorner, mouse.x, mouse.y) }
        onReleased: adjustSurface.endDrag()
      }

      MouseArea {
        id: swCorner
        visible: !window.isBand
        x: -apertureFrame.edgeSize / 2
        y: parent.height - apertureFrame.edgeSize * 0.9
        width: apertureFrame.edgeSize * 1.4
        height: apertureFrame.edgeSize * 1.4
        cursorShape: Qt.SizeBDiagCursor
        onPressed: function(mouse) { adjustSurface.beginDrag("sw", swCorner, mouse.x, mouse.y) }
        onPositionChanged: function(mouse) { adjustSurface.updateDrag(swCorner, mouse.x, mouse.y) }
        onReleased: adjustSurface.endDrag()
      }

      MouseArea {
        id: seCorner
        visible: !window.isBand
        x: parent.width - apertureFrame.edgeSize * 0.9
        y: parent.height - apertureFrame.edgeSize * 0.9
        width: apertureFrame.edgeSize * 1.4
        height: apertureFrame.edgeSize * 1.4
        cursorShape: Qt.SizeFDiagCursor
        onPressed: function(mouse) { adjustSurface.beginDrag("se", seCorner, mouse.x, mouse.y) }
        onPositionChanged: function(mouse) { adjustSurface.updateDrag(seCorner, mouse.x, mouse.y) }
        onReleased: adjustSurface.endDrag()
      }

      Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: -Style.space(3)
        width: Style.space(34)
        height: Style.space(4)
        radius: height / 2
        color: Qt.rgba(1, 1, 1, 0.72)
      }

      Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - Style.space(1)
        width: Style.space(34)
        height: Style.space(4)
        radius: height / 2
        color: Qt.rgba(1, 1, 1, 0.72)
      }

      Rectangle {
        visible: !window.isBand
        anchors.verticalCenter: parent.verticalCenter
        x: -Style.space(3)
        width: Style.space(4)
        height: Style.space(34)
        radius: width / 2
        color: Qt.rgba(1, 1, 1, 0.72)
      }

      Rectangle {
        visible: !window.isBand
        anchors.verticalCenter: parent.verticalCenter
        x: parent.width - Style.space(1)
        width: Style.space(4)
        height: Style.space(34)
        radius: width / 2
        color: Qt.rgba(1, 1, 1, 0.72)
      }
    }

    readonly property var hudPos: Model.hudPosition(
      { x: window.animX, y: window.animY, width: window.animW, height: window.animH },
      window.surfaceW,
      window.surfaceH,
      hudCard.width,
      hudCard.height
    )

    Rectangle {
      id: hudCard
      x: adjustSurface.hudPos.x
      y: adjustSurface.hudPos.y
      width: hudColumn.implicitWidth + Style.space(28)
      height: hudColumn.implicitHeight + Style.space(18)
      radius: Math.max(Style.space(10), Style.cornerRadius)
      color: Qt.rgba(0.08, 0.085, 0.10, 0.90)
      border.width: 1
      border.color: Qt.rgba(1, 1, 1, 0.16)

      Column {
        id: hudColumn
        anchors.centerIn: parent
        spacing: Style.space(6)

        Row {
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: Style.space(10)

          Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: strings.t("hud.summary")
              .arg(Commons.I18n.formatNumber(window.service ? window.service.approxLines : 5))
              .arg(Commons.I18n.formatNumber(Math.round(window.animW)))
              .arg(Commons.I18n.formatNumber(Math.round(window.animH)))
            color: Qt.rgba(1, 1, 1, 0.94)
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            font.bold: true
          }

          Rectangle {
            visible: !!window.service && window.service.hasPrevious
            width: undoLabel.implicitWidth + Style.space(14)
            height: Style.space(22)
            radius: height / 2
            color: undoMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.10)
            anchors.verticalCenter: parent.verticalCenter

            Text {
              id: undoLabel
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: strings.t("hud.restore")
              color: Qt.rgba(1, 1, 1, 0.92)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }

            MouseArea {
              id: undoMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: if (window.service) window.service.restorePrevious()
            }
          }

          Rectangle {
            width: doneLabel.implicitWidth + Style.space(14)
            height: Style.space(22)
            radius: height / 2
            color: doneMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(1, 1, 1, 0.12)
            anchors.verticalCenter: parent.verticalCenter

            Text {
              id: doneLabel
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: strings.t("hud.done")
              color: Qt.rgba(1, 1, 1, 0.95)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              font.bold: true
            }

            MouseArea {
              id: doneMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: if (window.service) window.service.setAdjusting(false)
            }
          }

          Rectangle {
            width: offLabel.implicitWidth + Style.space(14)
            height: Style.space(22)
            radius: height / 2
            color: offMouse.containsMouse ? Qt.rgba(0.95, 0.35, 0.32, 0.35) : Qt.rgba(1, 1, 1, 0.08)
            anchors.verticalCenter: parent.verticalCenter

            Text {
              id: offLabel
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: strings.t("hud.turnOff")
              color: Qt.rgba(1, 1, 1, 0.90)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }

            MouseArea {
              id: offMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: if (window.service) window.service.setActive(false)
            }
          }
        }

        Text {
          textFormat: Text.PlainText
          anchors.horizontalCenter: parent.horizontalCenter
          text: strings.t("hud.hints")
          color: Qt.rgba(1, 1, 1, 0.62)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
      }
    }
  }
}
