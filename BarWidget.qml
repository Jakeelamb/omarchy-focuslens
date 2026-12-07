import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "FocusLensModel.js" as Model

BarWidget {
  id: root
  moduleName: "io.github.jakeelamb.focuslens"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property bool previewActive: false
  property string previewMode: "box"
  property real previewDim: 0.64
  property int previewFeather: 32
  property real previewHeight: 156
  property bool previewBlur: true
  property bool previewGrip: true
  property bool previewFollow: false
  property bool previewShortcuts: false
  property string previewScrollMode: "glide"
  property bool previewSlowScroll: true
  property real previewScrollSpeed: 0.30

  readonly property var focusService: bar && bar.shell && typeof bar.shell.serviceFor === "function"
    ? bar.shell.serviceFor("io.github.jakeelamb.focuslens")
    : null

  readonly property bool lensActive: focusService ? focusService.active : previewActive
  readonly property bool lensAdjusting: focusService ? focusService.adjusting : false
  readonly property string lensMode: focusService ? focusService.mode : previewMode
  readonly property real lensDim: focusService ? focusService.dimOpacity : previewDim
  readonly property int lensFeather: focusService ? focusService.feather : previewFeather
  readonly property real lensHeight: focusService ? focusService.apertureHeight : previewHeight
  readonly property int lensLines: focusService ? focusService.approxLines : Model.linesForHeight(previewHeight, 28)
  readonly property bool lensBlur: focusService ? focusService.blurEnabled : previewBlur
  readonly property bool lensGrip: focusService ? focusService.showGrip : previewGrip
  readonly property bool lensFollow: focusService ? focusService.followCursor : previewFollow
  readonly property bool lensShortcuts: focusService ? focusService.shortcutsEnabled : previewShortcuts
  readonly property string lensScrollMode: focusService ? focusService.scrollMode : previewScrollMode
  readonly property bool lensSlowScroll: focusService ? focusService.slowScrollEnabled : previewSlowScroll
  readonly property real lensScrollSpeed: focusService ? focusService.scrollSpeed : previewScrollSpeed
  readonly property bool lensHasPrevious: focusService ? focusService.hasPrevious : false
  readonly property string lensAppKey: focusService ? focusService.activeAppKey : ""

  function close() {
    popupOpen = false
  }

  function toggleLens() {
    if (focusService) focusService.toggleActive()
    else previewActive = !previewActive
  }

  function setModeValue(next) {
    if (focusService) focusService.setMode(next)
    else previewMode = next
  }

  function setDimValue(next) {
    if (focusService) focusService.setDimOpacity(next)
    else previewDim = next
  }

  function setFeatherValue(next) {
    if (focusService) focusService.setFeather(next)
    else previewFeather = Math.round(next)
  }

  function setHeightValue(next) {
    if (focusService) focusService.setHeight(next)
    else previewHeight = Math.round(next)
  }

  function setLinesValue(count) {
    if (focusService) focusService.setLines(count)
    else previewHeight = Model.heightForLines(count, 28)
  }

  function setBlurValue(next) {
    if (focusService) focusService.setBlurEnabled(next)
    else previewBlur = next
  }

  function setGripValue(next) {
    if (focusService) focusService.setShowGrip(next)
    else previewGrip = next
  }

  function setFollowValue(next) {
    if (focusService) focusService.setFollowCursor(next)
    else previewFollow = next
  }

  function setShortcutsValue(next) {
    if (focusService) focusService.setShortcutsEnabled(next)
    else previewShortcuts = next
  }

  function setSlowScrollValue(next) {
    if (focusService) focusService.setSlowScrollEnabled(next)
    else previewSlowScroll = next
  }

  function setScrollModeValue(next) {
    if (focusService) focusService.setScrollMode(next)
    else previewScrollMode = next
  }

  function setScrollSpeedValue(next) {
    if (focusService) focusService.setScrollSpeed(next)
    else previewScrollSpeed = next
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.lensMode === "band" ? "󰽐" : "󰽏"
    active: root.lensActive
    activeColor: Commons.Color.accent
    dimmed: !root.lensActive
    tooltipText: root.lensActive ? strings.t("tooltip.active") : strings.t("tooltip.inactive")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.popupOpen = !root.popupOpen
      } else {
        root.toggleLens()
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(296))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(10)

      Row {
        width: parent.width
        spacing: Style.space(8)

        Column {
          width: parent.width - masterSwitch.implicitWidth - parent.spacing
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(2)

          Text {
            textFormat: Text.PlainText
            text: strings.t("title")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.bold: true
            width: parent.width
            elide: Text.ElideRight
          }

          Text {
            textFormat: Text.PlainText
            text: root.lensAdjusting
              ? strings.t("status.adjusting")
              : (root.lensActive
                ? (root.lensAppKey ? strings.t("status.activeApp").arg(root.lensAppKey) : strings.t("status.active"))
                : strings.t("status.offHint"))
            color: Qt.darker(Commons.Color.popups.text, 1.45)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            width: parent.width
            elide: Text.ElideRight
          }
        }

        ToggleSwitch {
          id: masterSwitch
          anchors.verticalCenter: parent.verticalCenter
          checked: root.lensActive
          foreground: Commons.Color.popups.text
          accent: Commons.Color.accent
          onToggled: root.toggleLens()
        }
      }

      PanelSeparator {
        foreground: Commons.Color.popups.text
      }

      Row {
        width: parent.width
        spacing: Style.space(8)

        Text {
          textFormat: Text.PlainText
          text: strings.t("mode.label")
          color: Qt.darker(Commons.Color.popups.text, 1.3)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width - shapeGroup.implicitWidth - parent.spacing
        }

        ButtonGroup {
          id: shapeGroup
          value: root.lensMode
          foreground: Commons.Color.popups.text
          background: Commons.Color.background
          accent: Commons.Color.accent
          fontFamily: Style.font.family
          fontSize: Style.font.bodySmall
          focusable: false
          options: [
            { value: "box", label: strings.t("mode.box") },
            { value: "band", label: strings.t("mode.band") }
          ]
          onChanged: function(nextValue) { root.setModeValue(nextValue) }
        }
      }

      Row {
        width: parent.width
        spacing: Style.space(6)

        Text {
          textFormat: Text.PlainText
          text: strings.t("presets.label")
          color: Qt.darker(Commons.Color.popups.text, 1.3)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width - presetRow.implicitWidth - parent.spacing
        }

        Row {
          id: presetRow
          spacing: Style.space(4)

          Repeater {
            model: [3, 5, 8, 12]

            Button {
              required property int modelData
              text: strings.t("presets.lines").arg(Commons.I18n.formatNumber(modelData))
              selected: root.lensLines === modelData
              bordered: true
              foreground: Commons.Color.popups.text
              background: Commons.Color.background
              accent: Commons.Color.accent
              fontFamily: Style.font.family
              fontSize: Style.font.caption
              horizontalPadding: Style.space(8)
              verticalPadding: Style.space(4)
              onClicked: root.setLinesValue(modelData)
            }
          }
        }
      }

      Column {
        width: parent.width
        spacing: Style.space(2)

        Row {
          width: parent.width

          Text {
            textFormat: Text.PlainText
            text: strings.t("slider.dim")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            width: parent.width - dimReadout.implicitWidth
          }

          Text {
            id: dimReadout
            textFormat: Text.PlainText
            text: strings.t("unit.percent").arg(Commons.I18n.formatNumber(Math.round(dimSlider.liveValue * 100)))
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }

        PanelSlider {
          id: dimSlider
          width: parent.width
          bar: root.bar
          minimum: 0.05
          maximum: 0.92
          step: 0.04
          value: root.lensDim
          onMoved: function(val) { root.setDimValue(val) }
        }
      }

      Column {
        width: parent.width
        spacing: Style.space(2)

        Row {
          width: parent.width

          Text {
            textFormat: Text.PlainText
            text: strings.t("slider.feather")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            width: parent.width - featherReadout.implicitWidth
          }

          Text {
            id: featherReadout
            textFormat: Text.PlainText
            text: strings.t("unit.px").arg(Commons.I18n.formatNumber(Math.round(featherSlider.liveValue)))
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }

        PanelSlider {
          id: featherSlider
          width: parent.width
          bar: root.bar
          minimum: 0
          maximum: 96
          step: 4
          integer: true
          value: root.lensFeather
          onMoved: function(val) { root.setFeatherValue(val) }
        }
      }

      Column {
        width: parent.width
        spacing: Style.space(2)

        Row {
          width: parent.width

          Text {
            textFormat: Text.PlainText
            text: strings.t("slider.height")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            width: parent.width - heightReadout.implicitWidth
          }

          Text {
            id: heightReadout
            textFormat: Text.PlainText
            text: strings.t("unit.px").arg(Commons.I18n.formatNumber(Math.round(heightSlider.liveValue)))
            color: Qt.darker(Commons.Color.popups.text, 1.35)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }

        PanelSlider {
          id: heightSlider
          width: parent.width
          bar: root.bar
          minimum: 40
          maximum: 600
          step: 14
          integer: true
          value: Math.min(600, Math.max(40, root.lensHeight))
          onMoved: function(val) { root.setHeightValue(val) }
        }
      }

      PanelSeparator {
        foreground: Commons.Color.popups.text
      }

      Column {
        width: parent.width
        spacing: Style.space(6)

        Row {
          width: parent.width

          Text {
            textFormat: Text.PlainText
            text: strings.t("toggle.blur")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - blurSwitch.implicitWidth
          }

          ToggleSwitch {
            id: blurSwitch
            trackHeight: Style.space(18)
            checked: root.lensBlur
            foreground: Commons.Color.popups.text
            accent: Commons.Color.accent
            onToggled: root.setBlurValue(!root.lensBlur)
          }
        }

        Row {
          width: parent.width

          Text {
            textFormat: Text.PlainText
            text: strings.t("toggle.grip")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - gripSwitch.implicitWidth
          }

          ToggleSwitch {
            id: gripSwitch
            trackHeight: Style.space(18)
            checked: root.lensGrip
            foreground: Commons.Color.popups.text
            accent: Commons.Color.accent
            onToggled: root.setGripValue(!root.lensGrip)
          }
        }

        Row {
          width: parent.width

          Text {
            textFormat: Text.PlainText
            text: strings.t("toggle.follow")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - followSwitch.implicitWidth
          }

          ToggleSwitch {
            id: followSwitch
            trackHeight: Style.space(18)
            checked: root.lensFollow
            foreground: Commons.Color.popups.text
            accent: Commons.Color.accent
            onToggled: root.setFollowValue(!root.lensFollow)
          }
        }

        Row {
          width: parent.width

          Text {
            textFormat: Text.PlainText
            text: strings.t("toggle.shortcuts")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - shortcutsSwitch.implicitWidth
          }

          ToggleSwitch {
            id: shortcutsSwitch
            trackHeight: Style.space(18)
            checked: root.lensShortcuts
            foreground: Commons.Color.popups.text
            accent: Commons.Color.accent
            onToggled: root.setShortcutsValue(!root.lensShortcuts)
          }
        }

        Row {
          width: parent.width

          Text {
            textFormat: Text.PlainText
            text: strings.t("toggle.slowScroll")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - slowScrollSwitch.implicitWidth
          }

          ToggleSwitch {
            id: slowScrollSwitch
            trackHeight: Style.space(18)
            checked: root.lensSlowScroll
            foreground: Commons.Color.popups.text
            accent: Commons.Color.accent
            onToggled: root.setSlowScrollValue(!root.lensSlowScroll)
          }
        }

        Column {
          visible: root.lensSlowScroll
          width: parent.width
          spacing: Style.space(6)

          Row {
            width: parent.width
            spacing: Style.space(8)

            Text {
              textFormat: Text.PlainText
              text: strings.t("scrollMode.label")
              color: Qt.darker(Commons.Color.popups.text, 1.3)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              anchors.verticalCenter: parent.verticalCenter
              width: parent.width - scrollModeGroup.implicitWidth - parent.spacing
            }

            ButtonGroup {
              id: scrollModeGroup
              value: root.lensScrollMode
              foreground: Commons.Color.popups.text
              background: Commons.Color.background
              accent: Commons.Color.accent
              fontFamily: Style.font.family
              fontSize: Style.font.caption
              focusable: false
              options: [
                { value: "glide", label: strings.t("scrollMode.glide") },
                { value: "slow", label: strings.t("scrollMode.slow") }
              ]
              onChanged: function(nextValue) { root.setScrollModeValue(nextValue) }
            }
          }

          Column {
            width: parent.width
            spacing: Style.space(2)

            Row {
              width: parent.width

              Text {
                textFormat: Text.PlainText
                text: strings.t("slider.scrollSpeed")
                color: Qt.darker(Commons.Color.popups.text, 1.2)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                width: parent.width - scrollSpeedReadout.implicitWidth
              }

              Text {
                id: scrollSpeedReadout
                textFormat: Text.PlainText
                text: strings.t("unit.percent").arg(Commons.I18n.formatNumber(Math.round(scrollSpeedSlider.liveValue * 100)))
                color: Qt.darker(Commons.Color.popups.text, 1.35)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
            }

            PanelSlider {
              id: scrollSpeedSlider
              width: parent.width
              bar: root.bar
              minimum: 0.08
              maximum: 1.0
              step: 0.05
              value: root.lensScrollSpeed
              onMoved: function(val) { root.setScrollSpeedValue(val) }
            }
          }
        }
      }

      PanelSeparator {
        foreground: Commons.Color.popups.text
      }

      Column {
        width: parent.width
        spacing: Style.space(6)

        Row {
          width: parent.width
          spacing: Style.space(6)

          Button {
            width: (parent.width - parent.spacing) / 2
            text: strings.t("action.adjust")
            bordered: true
            foreground: Commons.Color.popups.text
            background: Commons.Color.background
            accent: Commons.Color.accent
            fontFamily: Style.font.family
            fontSize: Style.font.bodySmall
            onClicked: {
              root.popupOpen = false
              if (root.focusService) root.focusService.setAdjusting(true)
            }
          }

          Button {
            width: (parent.width - parent.spacing) / 2
            text: strings.t("action.snap")
            bordered: true
            foreground: Commons.Color.popups.text
            background: Commons.Color.background
            accent: Commons.Color.accent
            fontFamily: Style.font.family
            fontSize: Style.font.bodySmall
            onClicked: {
              root.popupOpen = false
              if (root.focusService) {
                if (!root.focusService.active) root.focusService.setActive(true)
                root.focusService.snapToActiveWindow()
              }
            }
          }
        }

        Button {
          width: parent.width
          text: strings.t("action.restore")
          bordered: true
          enabled: root.lensHasPrevious
          opacity: enabled ? 1.0 : 0.45
          foreground: Commons.Color.popups.text
          background: Commons.Color.background
          accent: Commons.Color.accent
          fontFamily: Style.font.family
          fontSize: Style.font.bodySmall
          onClicked: {
            if (root.focusService) {
              if (!root.focusService.active) root.focusService.setActive(true)
              root.focusService.restorePrevious()
            }
          }
        }
      }
    }
  }
}
