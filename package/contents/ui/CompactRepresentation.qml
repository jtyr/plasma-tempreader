import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

import "../code/format.js" as Fmt

// The panel view: the temperature coloured by the stage, with a dot per
// stage below it. It blinks when the session needs attention.
MouseArea {
    id: compact

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property string label: root.widgetLabel
    readonly property var session: root.localMode ? null : root.session

    Layout.minimumWidth: vertical ? 0 : content.implicitWidth + Kirigami.Units.smallSpacing * 2
    Layout.minimumHeight: vertical ? content.implicitHeight : 0

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    onClicked: mouse => {
        if (mouse.button === Qt.MiddleButton) {
            if (root.localMode) {
                root.resetLocal();
            }
            return;
        }
        root.expanded = !root.expanded;
    }

    ColumnLayout {
        id: content

        anchors.centerIn: parent
        spacing: 0

        Text {
            Layout.alignment: Qt.AlignHCenter
            visible: compact.label.length > 0
            text: compact.label
            color: Kirigami.Theme.textColor
            font.pointSize: Kirigami.Theme.smallFont.pointSize
        }

        Text {
            id: tempText

            Layout.alignment: Qt.AlignHCenter
            text: isNaN(root.temp) || !root.online ? "--" : root.temp.toFixed(1) + "°"
            color: root.kindColor(root.stateKind)
            font.bold: root.active || root.localReached
            font.pixelSize: compact.vertical ? Kirigami.Units.gridUnit * 0.9
                : Math.max(Kirigami.Units.gridUnit * 0.8, Math.min(compact.height * (dots.visible ? 0.55 : 0.7), Kirigami.Units.gridUnit * 2))

            SequentialAnimation on opacity {
                running: root.attention
                loops: Animation.Infinite
                alwaysRunToEnd: true

                NumberAnimation {
                    to: 0.3
                    duration: 600
                }

                NumberAnimation {
                    to: 1
                    duration: 600
                }
            }
        }

        Row {
            id: dots

            Layout.alignment: Qt.AlignHCenter
            visible: compact.session !== null && root.active
            spacing: Kirigami.Units.smallSpacing / 2

            Repeater {
                model: compact.session && root.active ? compact.session.profile.stages.length : 0

                Rectangle {
                    readonly property bool done: !isNaN(Fmt.ms(compact.session.stages[index].ended))
                    readonly property bool current: index === compact.session.stage
                    readonly property color stageColor: root.kindColor(Fmt.stageKind(compact.session, index))

                    width: Math.round(Kirigami.Units.gridUnit * 0.35)
                    height: width
                    radius: width / 2
                    color: done || current ? stageColor : "transparent"
                    border.color: stageColor
                    border.width: 1
                    opacity: done ? 0.6 : 1
                }
            }
        }
    }
}
