import QtQuick

// The greeter belongs to Double Unix. ιχ is still to come.
Item {
  id: mark
  property color color
  width: 810
  height: 190
  Column {
    anchors.centerIn: parent
    spacing: mark.height * 0.05
    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "wnix"
      color: mark.color
      font.family: "DejaVu Sans Mono"
      font.pixelSize: Math.round(mark.height * 0.68)
      font.bold: true
      font.letterSpacing: -mark.height * 0.04
    }
    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: "D O U B L E   U N I X"
      color: mark.color
      font.family: "DejaVu Sans Mono"
      font.pixelSize: Math.round(mark.height * 0.11)
    }
  }
}
