import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.Ui
import qs.Commons
import qs.Commons as Commons

// Album art of the active MPRIS player in the bar; click opens a popup with the
// song, a progress bar and previous / play-pause / next. User plugins
// can't reach the omarchy.media service, so this talks to MPRIS directly.
BarWidget {
  id: root
  moduleName: "tomk.media"

  readonly property var players: Mpris.players ? Mpris.players.values : []
  // Spotify also registers a "Chromium" player for the same track that has no
  // art and can't skip, so rank players: playing, then controllable, then art.
  // A strict max keeps the pick stable instead of flipping between the two.
  function score(p) {
    return (p.isPlaying ? 4 : 0) + (p.canGoNext ? 2 : 0) + (p.trackArtUrl ? 1 : 0)
  }
  readonly property var player: {
    var best = null
    for (var i = 0; i < players.length; i++) {
      var p = players[i]
      if (!p || !(p.trackTitle || p.trackArtist)) continue
      if (!best || score(p) > score(best)) best = p
    }
    return best
  }

  readonly property bool hasMedia: player !== null && (player.trackTitle || player.trackArtist)
  readonly property bool playing: player !== null && player.isPlaying
  readonly property string title: player ? (player.trackTitle || "") : ""
  readonly property string artist: player ? (player.trackArtist || "") : ""
  readonly property string album: player && player.trackAlbum ? player.trackAlbum : ""
  readonly property string artUrl: player && player.trackArtUrl ? player.trackArtUrl : ""

  readonly property color foreground: bar ? bar.barForeground : Commons.Color.foreground
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property int thumbSize: barSize - Style.space(10)

  property bool popupOpen: false
  function close() { popupOpen = false }

  function run(action) {
    if (!player) return
    if (action === "playPause") player.togglePlaying()
    else if (action === "next") player.next()
    else if (action === "previous") player.previous()
  }

  function clock(seconds) {
    var s = Math.max(0, Math.floor(seconds))
    return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
  }

  visible: hasMedia
  implicitWidth: hasMedia ? (vertical ? barSize : row.implicitWidth + Style.space(14)) : 0
  implicitHeight: hasMedia ? barSize : 0

  Row {
    id: row
    anchors.centerIn: parent
    spacing: Style.space(6)

    Item {
      id: thumb
      width: root.thumbSize
      height: root.thumbSize
      anchors.verticalCenter: parent.verticalCenter

      Rectangle {
        anchors.fill: parent
        radius: Style.spacing.labelGap
        color: Style.normalFillFor(root.foreground, Commons.Color.accent)
        visible: art.status !== Image.Ready
      }

      Image {
        id: art
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize.width: width * 2
        sourceSize.height: height * 2
        source: root.artUrl
        opacity: root.playing ? 1.0 : 0.45
        Behavior on opacity { NumberAnimation { duration: 160 } }
      }

      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        // music note without art, pause mark over dimmed art while paused
        visible: art.status !== Image.Ready || !root.playing
        text: art.status !== Image.Ready ? "󰝚" : "󰏤"
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
      }
    }

    Text {
      textFormat: Text.PlainText
      anchors.verticalCenter: parent.verticalCenter
      visible: !root.vertical && root.title !== ""
      text: root.title
      width: Math.min(implicitWidth, Style.space(160))
      elide: Text.ElideRight
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
    }
  }

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton

    onClicked: function(mouse) {
      if (mouse.button === Qt.MiddleButton) root.run("playPause")
      else root.popupOpen = !root.popupOpen
    }
    onWheel: function(wheel) {
      root.run(wheel.angleDelta.y > 0 ? "previous" : "next")
    }
    onEntered: if (root.bar && !root.popupOpen) root.bar.showTooltip(root, root.title + (root.artist ? " — " + root.artist : ""))
    onExited: if (root.bar) root.bar.hideTooltip(root)
  }

  // MPRIS doesn't push position updates, so poll while the popup shows them
  Timer {
    interval: 1000
    repeat: true
    running: root.popupOpen && root.playing
    onTriggered: if (root.player) root.player.positionChanged()
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(300))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      anchors.fill: parent
      spacing: Style.space(10)

      Image {
        width: parent.width
        height: width
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        source: root.artUrl
        visible: status === Image.Ready
      }

      Column {
        width: parent.width
        spacing: Style.space(3)

        Text {
          textFormat: Text.PlainText
          text: root.title || "Nothing playing"
          color: root.bar.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.subtitle
          font.bold: true
          elide: Text.ElideRight
          width: parent.width
        }

        Text {
          textFormat: Text.PlainText
          text: root.artist
          color: Qt.darker(root.bar.foreground, 1.3)
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          elide: Text.ElideRight
          width: parent.width
          visible: text !== ""
        }

        Text {
          textFormat: Text.PlainText
          text: root.album
          color: Qt.darker(root.bar.foreground, 1.6)
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
          width: parent.width
          visible: text !== ""
        }
      }

      Column {
        width: parent.width
        spacing: Style.space(3)
        visible: root.player !== null && root.player.lengthSupported && root.player.length > 0

        Rectangle {
          width: parent.width
          height: Style.space(4)
          radius: height / 2
          color: Qt.darker(root.bar.foreground, 3)

          Rectangle {
            height: parent.height
            radius: parent.radius
            color: Commons.Color.accent
            width: root.player && root.player.length > 0
              ? parent.width * Math.min(1, root.player.position / root.player.length) : 0
          }
        }

        Item {
          width: parent.width
          height: elapsed.implicitHeight

          Text {
            id: elapsed
            textFormat: Text.PlainText
            text: root.player ? root.clock(root.player.position) : ""
            color: Qt.darker(root.bar.foreground, 1.6)
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
          }

          Text {
            anchors.right: parent.right
            textFormat: Text.PlainText
            text: root.player ? root.clock(root.player.length) : ""
            color: Qt.darker(root.bar.foreground, 1.6)
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
          }
        }
      }

      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(6)

        Button {
          iconText: "󰒮"
          foreground: root.bar.foreground
          horizontalPadding: Style.spacing.controlPaddingX
          verticalPadding: Style.spacing.controlPaddingY
          enabled: root.player && root.player.canGoPrevious
          opacity: enabled ? 1.0 : 0.4
          onClicked: root.run("previous")
        }

        Button {
          iconText: root.playing ? "󰏤" : "󰐊"
          foreground: root.bar.foreground
          horizontalPadding: Style.spacing.panelGap
          verticalPadding: Style.spacing.controlPaddingY
          iconSize: Style.font.iconLarge
          enabled: root.player && (root.player.canTogglePlaying || root.player.canPlay || root.player.canPause)
          opacity: enabled ? 1.0 : 0.4
          onClicked: root.run("playPause")
        }

        Button {
          iconText: "󰒭"
          foreground: root.bar.foreground
          horizontalPadding: Style.spacing.controlPaddingX
          verticalPadding: Style.spacing.controlPaddingY
          enabled: root.player && root.player.canGoNext
          opacity: enabled ? 1.0 : 0.4
          onClicked: root.run("next")
        }
      }
    }
  }
}
