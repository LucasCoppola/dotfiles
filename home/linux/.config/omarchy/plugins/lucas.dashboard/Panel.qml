import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Panel {
  id: root
  moduleName: "lucas.dashboard"
  ipcTarget: "lucas.dashboard"
  manageIpc: false

  readonly property color foreground: bar?.foreground ?? Commons.Color.foreground
  readonly property color warningColor: Util.mix(Commons.Color.warning, foreground, 0.28)
  readonly property color detailColor: Util.alpha(foreground, 0.78)
  readonly property color segmentColor: Util.mix(Commons.Color.accent, foreground, 0.24)
  readonly property color trackColor: Util.alpha(foreground, 0.13)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property string home: Quickshell.env("HOME") || ""
  readonly property string pluginDir: home + "/.config/omarchy/plugins/lucas.dashboard"

  property var systemStatus: ({})

  function openBtop() {
    if (!bar) return
    root.close()
    bar.run("omarchy-launch-or-focus-tui btop")
  }

  function parseRecord(raw, fallback, sourceName) {
    try {
      var parsed = JSON.parse(String(raw || ""))
      return parsed && typeof parsed === "object" ? parsed : fallback
    } catch (error) {
      console.warn("lucas.dashboard", "Invalid " + sourceName + " data", error)
      return fallback
    }
  }

  function refreshSystem() {
    if (!systemProcess.running) systemProcess.running = true
  }

  onOpenedChanged: if (opened) {
    refreshSystem()
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  visible: true
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  IpcHandler {
    target: root.ipcTarget
    function open(): void { root.open() }
    function close(): void { root.close() }
    function toggle(): void { root.toggle() }
    function refresh(): string { root.refreshSystem(); return "ok" }
  }

  Process {
    id: systemProcess
    command: [root.pluginDir + "/scripts/dashboard-system-status"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.systemStatus = root.parseRecord(text, root.systemStatus, "system")
    }
  }

  Timer {
    interval: 5000
    running: root.opened
    repeat: true
    onTriggered: root.refreshSystem()
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰣇"
    fontSize: 15
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.RightButton && root.bar) root.bar.run("xdg-terminal-exec")
      else if (buttonCode === Qt.MiddleButton) root.refreshSystem()
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: dashboardPanel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: fittedContentWidth(Style.space(382))
    contentHeight: fittedContentHeight(dashboardColumn.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onActivateRequested: root.openBtop()
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(text) {
        if (text === "r" || text === "R") root.refreshSystem()
      }

      Column {
        id: dashboardColumn
        width: parent.width
        spacing: 0

        InstrumentText {
          text: "System meters"
          font.pixelSize: Style.font.title
          font.bold: true
          bottomPadding: Style.space(12)
        }

        Rectangle { width: parent.width; height: 1; color: root.trackColor }

        Item {
          id: instruments
          width: parent.width
          implicitHeight: Math.max(cpuGauge.implicitHeight, memoryGauge.implicitHeight) + Style.space(28)
          height: implicitHeight
          readonly property real gaugeWidth: Math.max(0, width / 2 - Style.space(14))

          ResourceGauge {
            id: cpuGauge
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: instruments.gaugeWidth
            title: "CPU"
            percent: root.systemStatus.cpuPercent ?? -1
            detail: (root.systemStatus.cpuTemperature ? root.systemStatus.cpuTemperature + "°C · " : "")
              + (root.systemStatus.load ? "Load " + root.systemStatus.load : "—")
            warning: percent >= 90 || Number(root.systemStatus.cpuTemperature || 0) >= 90
          }

          Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            height: parent.height
            width: 1
            color: root.trackColor
          }

          ResourceGauge {
            id: memoryGauge
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: instruments.gaugeWidth
            title: "Memory"
            percent: root.systemStatus.memoryPercent ?? -1
            detail: root.systemStatus.memoryAvailableGiB === undefined ? "—"
              : root.systemStatus.memoryAvailableGiB + " GiB available"
          }
        }

        Rectangle { width: parent.width; height: 1; color: root.trackColor }

        Item {
          width: parent.width
          height: btopButton.implicitHeight + Style.space(10)

          InstrumentText {
            anchors.left: parent.left
            anchors.verticalCenter: btopButton.verticalCenter
            text: root.systemStatus.cpuPercent === undefined ? "Reading system…" : "Current usage"
            color: root.detailColor
            font.pixelSize: Style.font.caption
          }
          Button {
            id: btopButton
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            text: "Open btop ↗"
            tooltipText: "Open btop (Enter)"
            foreground: root.foreground
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            horizontalPadding: Style.space(8)
            verticalPadding: Style.space(4)
            bordered: true
            onClicked: root.openBtop()
          }
        }
      }
    }
  }

  component InstrumentText: Text {
    textFormat: Text.PlainText
    color: root.foreground
    font.family: root.fontFamily
  }

  component ResourceGauge: Column {
    id: gauge
    required property string title
    required property int percent
    required property string detail
    property bool warning: percent >= 90
    readonly property color fillColor: warning ? root.warningColor : root.segmentColor
    readonly property int segmentCount: 20
    // Each segment represents 5%; only a full reading lights the final one.
    readonly property int litSegments: percent >= 100 ? segmentCount
      : Math.max(0, Math.min(segmentCount - 1, Math.round(percent * segmentCount / 100)))
    spacing: Style.space(9)

    InstrumentText {
      text: gauge.title
      font.pixelSize: Style.font.body
      font.bold: true
    }

    Item {
      width: parent.width
      height: usageNumber.implicitHeight

      InstrumentText {
        id: usageNumber
        text: gauge.percent >= 0 ? String(gauge.percent) : "—"
        color: gauge.warning ? root.warningColor : root.foreground
        font.pixelSize: Style.font.displayLarge
      }
      InstrumentText {
        visible: gauge.percent >= 0
        anchors.left: usageNumber.right
        anchors.leftMargin: Style.space(2)
        anchors.baseline: usageNumber.baseline
        text: "%"
        color: usageNumber.color
        font.pixelSize: Style.font.title
      }
    }

    Row {
      id: usageSegments
      width: parent.width
      height: Style.space(8)
      spacing: Math.max(1, Style.space(2))

      Repeater {
        model: gauge.segmentCount
        Rectangle {
          required property int index
          width: Math.max(0, (usageSegments.width - usageSegments.spacing * (gauge.segmentCount - 1)) / gauge.segmentCount)
          height: usageSegments.height
          radius: 1
          color: index < gauge.litSegments ? gauge.fillColor : root.trackColor
        }
      }
    }

    InstrumentText {
      width: parent.width
      text: gauge.detail
      color: root.detailColor
      font.pixelSize: Style.font.bodySmall
      elide: Text.ElideRight
    }
  }
}
