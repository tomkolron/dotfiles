import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Bar icon with pipeline progress; click opens a popup listing the active
// pipelines (or the last finished one) and their jobs. status.py does the
// GitLab calls and the once-per-pipeline notifications.
Panel {
  id: root
  moduleName: "tomk.gitlab-ci"
  ipcTarget: "tomk.gitlab-ci"
  manageIpc: false

  property var status: null
  property real now: Date.now()

  readonly property var active: status && status.active ? status.active : []
  readonly property var last: status ? status.last : null
  readonly property bool running: active.length > 0
  readonly property var shown: running ? active : (last ? [last] : [])
  readonly property int done: active.reduce(function(n, p) { return n + p.done }, 0)
  readonly property int total: active.reduce(function(n, p) { return n + p.total }, 0)
  // pipelines active since the runner was last idle; with several, count those instead of jobs
  readonly property var batch: status && status.batch ? status.batch : { done: 0, total: 0 }
  readonly property bool multiple: running && batch.total > 1
  readonly property bool lastFailed: !running && last !== null && last.status === "failed"
  readonly property bool runnerOnline: status !== null && status.runner && status.runner.status === "online"

  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color urgent: bar ? bar.urgent : Commons.Color.urgent
  readonly property color accent: Commons.Color.accent
  readonly property color dim: Qt.darker(foreground, 1.55)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property string scriptPath: Qt.resolvedUrl("status.py").toString().replace("file://", "")

  function refresh(force) {
    if (statusProc.running) return
    statusProc.command = force ? ["python3", scriptPath, "--force"] : ["python3", scriptPath]
    statusProc.running = true
  }

  function openUrl(url) {
    if (url) Quickshell.execDetached(["xdg-open", url])
  }

  function clock(seconds) {
    var s = Math.max(0, Math.round(seconds))
    return Math.floor(s / 60) + "m" + String(s % 60).padStart(2, "0") + "s"
  }

  function jobTime(job) {
    if (job.status === "running" && job.started_at)
      return clock((now - Date.parse(job.started_at)) / 1000)
    if (job.duration) return clock(job.duration)
    return ""
  }

  function glyph(state) {
    switch (state) {
      case "success": return ""
      case "failed": return ""
      case "running": return ""
      case "canceled": return ""
      case "manual": return ""
      case "skipped": return ""
      default: return ""
    }
  }

  function stateColor(state) {
    if (state === "failed") return urgent
    if (state === "running") return accent
    if (state === "success") return foreground
    return dim
  }

  // Running pipelines closest to done first, then the queue in the order it'll start.
  readonly property var inProgress: active.filter(function(p) { return p.status === "running" })
    .sort(function(a, b) { return progress(b) - progress(a) })
  readonly property var waiting: active.filter(function(p) { return p.status !== "running" })
    .sort(function(a, b) { return a.id - b.id })

  // Pipeline ids whose job list is unfolded in the popup.
  property var expanded: ({})

  function toggleExpanded(id) {
    var next = Object.assign({}, expanded)
    next[id] = !next[id]
    expanded = next
  }

  function progress(p) {
    return p.total > 0 ? p.done / p.total : 0
  }

  function failedJobs(p) {
    return p.jobs.filter(function(j) { return j.status === "failed" && !j.allow_failure })
  }

  function runningJobs(p) {
    return p.jobs.filter(function(j) { return j.status === "running" })
  }

  // One line under the pipeline title saying what it's doing right now.
  function pipelineNow(p) {
    var failed = failedJobs(p)
    var runningNow = runningJobs(p)
    var parts = []
    if (runningNow.length > 0)
      parts.push("Running " + runningNow.map(function(j) { return j.name + " " + jobTime(j) }).join(", "))
    else if (p.status === "running")
      parts.push("Starting next job")
    else if (p.status === "success" || p.status === "failed" || p.status === "canceled")
      parts.push(p.status === "success" ? "Passed" : p.status === "failed" ? "Failed" : "Canceled")
    else
      parts.push("Waiting for the runner")
    if (failed.length > 0 && p.status !== "failed") parts.push(failed.length + " failed")
    return parts.join(" · ")
  }

  function heroMeta() {
    if (!status) return "Loading…"
    if (status.error) return status.error
    if (!running) return "Nothing running"
    var counts = []
    if (inProgress.length) counts.push(inProgress.length + " running")
    if (waiting.length) counts.push(waiting.length + " waiting")
    var finished = multiple ? batch.done + "/" + batch.total + " done · " : ""
    return finished + counts.join(" · ")
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  onOpenedChanged: if (opened) {
    now = Date.now()
    refresh(true)
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  Process {
    id: statusProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try { root.status = JSON.parse(text) } catch (e) {}
      }
    }
  }

  Timer {
    interval: root.opened ? 5000 : 10000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh(false)
  }

  // Ticks the running jobs' elapsed time while the popup is open.
  Timer {
    interval: 1000
    running: root.opened && root.running
    repeat: true
    onTriggered: root.now = Date.now()
  }

  // Icon plus done/total: pipelines while several are in flight, the running
  // pipeline's jobs when it's just one, otherwise the last finished pipeline's jobs. Stacked on a vertical bar, side by side on
  // a horizontal one.
  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    tooltipText: ""
    text: {
      var p = root.multiple ? root.batch : root.running ? { done: root.done, total: root.total } : root.last
      var count = p ? p.done + "/" + p.total : ""
      return "" + (count ? (vertical ? "\n" : " ") + count : "")
    }
    foreground: root.accent
    activeColor: root.urgent
    active: root.lastFailed
    // Shrink counts like 12/16 so they still fit a vertical bar's width.
    fontSize: vertical && text.length > 5 ? Style.font.caption : Style.font.bodySmall
    onPressed: function(b) {
      if (b === Qt.RightButton) root.openUrl("https://gitlab.com/Tomkolron/nexora/-/pipelines")
      else if (b === Qt.MiddleButton) root.refresh(true)
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(400))
    contentHeight: panel.fittedContentHeight(column.implicitHeight, Style.space(600))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) { if (t === "r" || t === "R") root.refresh(true) }

      Flickable {
        id: panelFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
          id: column
          width: panelFlick.width
          spacing: Style.space(12)

          PanelHero {
            width: parent.width
            title: "GitLab CI"
            meta: root.heroMeta()
            detail: root.status === null ? "" : (root.runnerOnline ? "Runner online" : "Runner offline: jobs can't start")
            foreground: root.foreground
            fontFamily: root.fontFamily
            iconOpacity: root.running ? 1.0 : 0.5
            iconComponent: Component {
              Text {
                text: ""
                color: root.lastFailed ? root.urgent : root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.display
              }
            }
          }

          Text {
            visible: root.status !== null && root.shown.length === 0
            width: parent.width
            text: "No pipelines yet."
            color: root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
            horizontalAlignment: Text.AlignHCenter
          }

          PipelineGroup {
            width: parent.width
            title: "Running"
            pipelines: root.inProgress
          }

          PipelineGroup {
            width: parent.width
            title: "Waiting to start"
            pipelines: root.waiting
          }

          PipelineGroup {
            width: parent.width
            title: "Last pipeline"
            pipelines: !root.running && root.last ? [root.last] : []
            unfolded: true
          }
        }
      }
    }
  }

  // A titled list of pipeline cards; hidden when it has none.
  component PipelineGroup: Column {
    id: group
    property string title: ""
    property var pipelines: []
    property bool unfolded: false

    visible: pipelines.length > 0
    spacing: Style.space(6)

    PanelSeparator { foreground: root.foreground }

    PanelSectionHeader {
      width: parent.width
      text: group.title.toUpperCase() + (group.pipelines.length > 1 ? "  ·  " + group.pipelines.length : "")
      foreground: root.foreground
      fontFamily: root.fontFamily
    }

    Repeater {
      model: group.pipelines
      PipelineCard {
        required property var modelData
        width: group.width
        pipeline: modelData
        unfolded: group.unfolded || !!root.expanded[modelData.id]
      }
    }
  }

  // One pipeline: name, commit, progress and what it's doing now. Clicking it
  // unfolds the job list; the arrow opens the pipeline on GitLab.
  component PipelineCard: CursorSurface {
    id: card
    property var pipeline: null
    property bool unfolded: false

    readonly property bool failed: pipeline.status === "failed" || root.failedJobs(pipeline).length > 0
    // Queued pipelines sit under "Waiting to start", so the bar and status line add nothing.
    readonly property bool queued: ["running", "success", "failed", "canceled"].indexOf(pipeline.status) === -1 && !failed

    hasCursor: cardMouse.containsMouse
    foreground: root.foreground
    implicitHeight: cardColumn.implicitHeight + Style.space(12)

    MouseArea {
      id: cardMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: root.toggleExpanded(card.pipeline.id)
    }

    Column {
      id: cardColumn
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.leftMargin: Style.space(8)
      anchors.rightMargin: Style.space(8)
      spacing: Style.space(4)

      RowLayout {
        width: parent.width
        spacing: Style.space(8)

        Text {
          textFormat: Text.PlainText
          Layout.fillWidth: true
          text: card.pipeline.ref
          color: card.failed ? root.urgent : root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          font.bold: true
          elide: Text.ElideRight
        }

        Text {
          textFormat: Text.PlainText
          text: card.pipeline.done + "/" + card.pipeline.total + " jobs"
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
        }

        Text {
          text: "󰏌"
          color: openMouse.containsMouse ? root.accent : root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.body

          MouseArea {
            id: openMouse
            anchors.fill: parent
            anchors.margins: -Style.space(4)
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.openUrl(card.pipeline.url)
          }
        }
      }

      Text {
        textFormat: Text.PlainText
        width: parent.width
        text: card.pipeline.commit
        color: root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        elide: Text.ElideRight
      }

      Rectangle {
        visible: !card.queued
        width: parent.width
        height: Style.space(3)
        radius: height / 2
        color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.12)

        Rectangle {
          width: parent.width * root.progress(card.pipeline)
          height: parent.height
          radius: parent.radius
          color: card.failed ? root.urgent : root.accent
        }
      }

      Text {
        visible: !card.queued
        textFormat: Text.PlainText
        width: parent.width
        text: root.pipelineNow(card.pipeline)
        color: card.failed ? root.urgent : root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        elide: Text.ElideRight
      }

      Repeater {
        model: card.unfolded ? card.pipeline.jobs : []
        JobRow {
          required property var modelData
          width: cardColumn.width
          job: modelData
        }
      }
    }
  }

  component JobRow: CursorSurface {
    id: row
    property var job: null

    hasCursor: rowMouse.containsMouse
    foreground: root.foreground
    implicitHeight: rowLayout.implicitHeight + Style.space(8)

    MouseArea {
      id: rowMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: root.openUrl(row.job.url)
    }

    RowLayout {
      id: rowLayout
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.leftMargin: Style.space(8)
      anchors.rightMargin: Style.space(8)
      spacing: Style.space(8)

      Text {
        id: stateGlyph
        text: root.glyph(row.job.status)
        color: root.stateColor(row.job.status)
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        Layout.alignment: Qt.AlignVCenter

        RotationAnimation on rotation {
          running: row.job.status === "running" && root.opened
          from: 0
          to: 360
          duration: 1200
          loops: Animation.Infinite
        }
      }

      Text {
        textFormat: Text.PlainText
        Layout.fillWidth: true
        text: row.job.name
        color: row.job.status === "skipped" || row.job.status === "manual" ? root.dim : root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        elide: Text.ElideRight
      }

      Text {
        textFormat: Text.PlainText
        text: row.job.status === "running" || row.job.duration ? root.jobTime(row.job) : row.job.status
        color: root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        Layout.alignment: Qt.AlignVCenter
      }
    }
  }
}
