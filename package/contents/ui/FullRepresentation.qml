import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras

import "../code/format.js" as Fmt

// The popup: the session progress with the chart, the stages, the latest
// log entries and the controls, or starting a new session.
PlasmaExtras.Representation {
    id: full

    readonly property var session: root.localMode ? null : root.session
    readonly property bool active: root.active && !root.localMode
    readonly property bool waiting: active && session.status === "waiting"
    readonly property var stage: session ? session.profile.stages[session.stage] : null
    // Starting a new session was requested while the last one is shown.
    property bool showStart: false
    // The button waiting for a second click to confirm: "skip" or "stop".
    property string confirm: ""

    onActiveChanged: {
        showStart = false;
        confirm = "";
    }

    Timer {
        id: confirmTimer

        interval: 4000
        onTriggered: full.confirm = ""
    }

    // Runs the command on the second click within a few seconds.
    function confirmed(name, method, path) {
        if (confirm === name) {
            confirm = "";
            confirmTimer.stop();
            root.command(method, path, null);
        } else {
            confirm = name;
            confirmTimer.restart();
        }
    }

    Layout.preferredWidth: Kirigami.Units.gridUnit * 24
    Layout.preferredHeight: Kirigami.Units.gridUnit * 30
    Layout.minimumWidth: Kirigami.Units.gridUnit * 18
    Layout.minimumHeight: Kirigami.Units.gridUnit * 14

    collapseMarginsHint: true

    header: PlasmaExtras.PlasmoidHeading {
        RowLayout {
            anchors.fill: parent

            PlasmaExtras.Heading {
                Layout.fillWidth: true
                level: 2
                elide: Text.ElideRight
                text: full.session && !full.showStart ? full.session.profile.name
                    : root.localMode ? i18n("Local threshold") : i18n("Temp Reader")
            }

            PlasmaComponents.ToolButton {
                visible: !root.localMode
                icon.name: "internet-web-browser"
                display: PlasmaComponents.AbstractButton.IconOnly
                text: i18n("Open the web app")
                onClicked: Qt.openUrlExternally(root.serverUrl + "/")

                PlasmaComponents.ToolTip.text: text
                PlasmaComponents.ToolTip.visible: hovered
            }
        }
    }

    contentItem: PlasmaComponents.ScrollView {
        id: scroll

        PlasmaComponents.ScrollBar.horizontal.policy: PlasmaComponents.ScrollBar.AlwaysOff

        ColumnLayout {
            width: scroll.availableWidth
            spacing: Kirigami.Units.largeSpacing

            Kirigami.InlineMessage {
                Layout.fillWidth: true
                visible: text.length > 0
                type: Kirigami.MessageType.Error
                text: !root.online ? i18n("The server %1 is not reachable.", root.serverUrl) : root.error
            }

            // The temperature with the stage and the trend.
            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing

                PlasmaComponents.Label {
                    text: isNaN(root.temp) ? "--.-" : root.temp.toFixed(1)
                    font.pixelSize: Kirigami.Units.gridUnit * 3
                    font.weight: Font.Bold
                    color: root.kindColor(root.stateKind)
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    PlasmaComponents.Label {
                        text: "°C"
                        opacity: 0.7
                    }

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        visible: full.session !== null && !full.showStart
                        elide: Text.ElideRight
                        font.weight: Font.DemiBold
                        color: root.kindColor(root.stateKind)
                        text: !full.session ? "" : {
                            finished: i18n("Finished"),
                            stopped: i18n("Stopped"),
                            waiting: i18n("Waiting · %1 done", full.stage.name),
                            running: i18n("Stage %1 of %2 · %3", full.session.stage + 1,
                                full.session.profile.stages.length, full.stage.name),
                        }[full.session.status]
                    }

                    PlasmaComponents.Label {
                        visible: full.active && full.session.trend !== undefined
                        opacity: 0.7
                        text: {
                            const t = full.session ? full.session.trend : undefined;
                            if (t === undefined) {
                                return "";
                            }
                            return Math.abs(t) < 0.15 ? i18n("Steady")
                                : (t > 0 ? i18n("Rising %1 °C/min", Math.abs(t).toFixed(1))
                                    : i18n("Falling %1 °C/min", Math.abs(t).toFixed(1)));
                        }
                    }

                    PlasmaComponents.Label {
                        visible: root.localMode
                        opacity: 0.7
                        text: root.localReached ? i18n("Reached %1 °C", Fmt.temp(root.localThreshold))
                            : i18n("Alert at %1 °C", Fmt.temp(root.localThreshold))
                    }
                }
            }

            // The focus of the current stage.
            ColumnLayout {
                Layout.fillWidth: true
                visible: full.session !== null && !full.showStart
                spacing: Kirigami.Units.smallSpacing

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    font.weight: Font.DemiBold
                    text: full.session ? Fmt.focus(full.session, root.receivedAt, root.now) : ""
                }

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    wrapMode: Text.Wrap
                    color: Kirigami.Theme.negativeTextColor
                    text: {
                        if (!full.active || !full.stage || full.stage.type !== "hold" || full.session.temp === undefined) {
                            return full.active && full.session.sensorLost ? i18n("No reading from the sensor.") : "";
                        }
                        const rs = full.session.stages[full.session.stage];
                        if (!rs.bandEntered) {
                            return "";
                        }
                        if (full.session.temp < full.stage.min) {
                            return i18n("Below %1 °C, turn the heat up.", Fmt.temp(full.stage.min));
                        }
                        if (full.session.temp > full.stage.max) {
                            return i18n("Above %1 °C, turn the heat down.", Fmt.temp(full.stage.max));
                        }
                        return "";
                    }
                }

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    visible: full.waiting
                    wrapMode: Text.Wrap
                    text: {
                        if (!full.waiting) {
                            return "";
                        }
                        const w = full.session.log.slice().reverse().find(e => e.kind === "wait");
                        return w ? w.message : "";
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Kirigami.Units.smallSpacing * 1.5
                    radius: height / 2
                    color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.15)

                    Rectangle {
                        width: parent.width * (full.session ? Fmt.progress(full.session, root.receivedAt, root.now) : 0)
                        height: parent.height
                        radius: parent.radius
                        color: root.kindColor(root.stateKind)
                    }
                }

                Repeater {
                    model: full.active && full.stage ? full.stage.alerts || [] : []

                    PlasmaComponents.Label {
                        required property var modelData
                        required property int index
                        readonly property double at: Fmt.ms((full.session.alertEtas || [])[index])

                        Layout.fillWidth: true
                        visible: modelData.at !== undefined && !isNaN(at)
                        wrapMode: Text.Wrap
                        opacity: 0.8
                        text: visible ? i18n("%1 °C: %2 in %3", Fmt.temp(modelData.at), modelData.message.replace(/\.$/, ""),
                            Fmt.eta((at - root.now) / 1000)) : ""
                    }
                }

                PlasmaComponents.Label {
                    visible: full.session !== null && !isNaN(Fmt.ms(full.session.finish))
                    opacity: 0.7
                    text: !full.session ? "" : full.session.status === "finished"
                        ? i18n("Started %1, finished %2", Fmt.clock(Fmt.ms(full.session.started)), Fmt.clock(Fmt.ms(full.session.ended)))
                        : i18n("Started %1, expected finish ~%2", Fmt.clock(Fmt.ms(full.session.started)), Fmt.clock(Fmt.ms(full.session.finish)))
                }
            }

            Chart {
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 8
                visible: full.session !== null && !full.showStart
                session: full.session
                points: root.points
                now: root.now
            }

            // The stages.
            ColumnLayout {
                Layout.fillWidth: true
                visible: full.session !== null && !full.showStart
                spacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: full.session ? full.session.profile.stages : []

                    RowLayout {
                        id: stageRow

                        required property var modelData
                        required property int index
                        readonly property var rs: full.session.stages[index]
                        readonly property var plan: full.session.plan[index] || {}
                        readonly property bool done: !isNaN(Fmt.ms(rs.ended))
                        readonly property bool current: index === full.session.stage && full.active
                        readonly property color stageColor: root.kindColor(Fmt.stageKind(full.session, index))

                        Layout.fillWidth: true
                        opacity: done || current ? 1 : 0.6

                        Rectangle {
                            implicitWidth: Kirigami.Units.gridUnit * 0.6
                            implicitHeight: implicitWidth
                            radius: width / 2
                            color: stageRow.done || stageRow.current ? stageRow.stageColor : "transparent"
                            border.color: stageRow.stageColor
                            border.width: 2
                        }

                        PlasmaComponents.Label {
                            text: stageRow.modelData.name
                            font.weight: stageRow.current ? Font.Bold : Font.Normal
                        }

                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            opacity: 0.7
                            text: Fmt.summary(stageRow.modelData)
                        }

                        PlasmaComponents.Label {
                            opacity: 0.7
                            text: {
                                const s = Fmt.ms(stageRow.plan.start), e = Fmt.ms(stageRow.plan.end);
                                if (stageRow.done) {
                                    return Fmt.clock(Fmt.ms(stageRow.rs.started)) + "–" + Fmt.clock(Fmt.ms(stageRow.rs.ended));
                                }
                                if (!full.active) {
                                    return "";
                                }
                                if (isNaN(s)) {
                                    return "";
                                }
                                return (stageRow.current ? "" : "~") + Fmt.clock(s) + (isNaN(e) ? "" : "–" + Fmt.clock(e));
                            }
                        }
                    }
                }
            }

            // The latest log entries.
            ColumnLayout {
                Layout.fillWidth: true
                visible: full.session !== null && !full.showStart
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Separator {
                    Layout.fillWidth: true
                }

                Repeater {
                    model: full.session ? full.session.log.slice(-4).reverse() : []

                    RowLayout {
                        required property var modelData

                        Layout.fillWidth: true

                        PlasmaComponents.Label {
                            opacity: 0.7
                            text: Fmt.clock(Fmt.ms(modelData.time))
                        }

                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            color: modelData.kind === "alert" ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                            text: modelData.message
                        }
                    }
                }
            }

            // Starting a new session.
            ColumnLayout {
                Layout.fillWidth: true
                visible: !root.localMode && root.online && (!full.session || full.showStart)
                spacing: Kirigami.Units.smallSpacing

                PlasmaExtras.Heading {
                    level: 4
                    text: i18n("Start a session")
                }

                Repeater {
                    model: root.profiles

                    PlasmaComponents.Button {
                        required property var modelData

                        Layout.fillWidth: true
                        enabled: modelData.error === undefined
                        text: modelData.name || modelData.id
                        icon.name: "media-playback-start"
                        onClicked: {
                            full.showStart = false;
                            root.start({ profile: modelData.id });
                        }

                        PlasmaComponents.ToolTip.text: modelData.error || modelData.description || ""
                        PlasmaComponents.ToolTip.visible: hovered && PlasmaComponents.ToolTip.text.length > 0
                    }
                }

                RowLayout {
                    Layout.fillWidth: true

                    PlasmaComponents.TextField {
                        id: threshold

                        Layout.fillWidth: true
                        placeholderText: i18n("Quick threshold in °C")
                        inputMethodHints: Qt.ImhFormattedNumbersOnly
                        validator: DoubleValidator {
                            bottom: -55
                            top: 125
                            notation: DoubleValidator.StandardNotation
                        }
                        onAccepted: thresholdButton.clicked()
                    }

                    PlasmaComponents.Button {
                        id: thresholdButton

                        enabled: threshold.acceptableInput
                        text: i18n("Start")
                        onClicked: {
                            full.showStart = false;
                            root.start({ threshold: Number(threshold.text.replace(",", ".")) });
                        }
                    }
                }
            }
        }
    }

    footer: PlasmaExtras.PlasmoidHeading {
        position: PlasmaComponents.ToolBar.Footer
        visible: full.active || root.localMode || full.session !== null

        RowLayout {
            id: buttons

            anchors.fill: parent

            Item {
                Layout.fillWidth: true
            }

            PlasmaComponents.Button {
                visible: full.active && full.session.needsAck
                icon.name: "checkmark"
                text: i18n("Acknowledge")
                onClicked: root.command("POST", "/api/v2/session/ack", null)
            }

            PlasmaComponents.Button {
                visible: full.active
                icon.name: "go-next"
                text: full.waiting ? i18n("Next stage") : full.confirm === "skip" ? i18n("Really skip?") : i18n("Skip stage")
                onClicked: {
                    if (full.waiting) {
                        root.command("POST", "/api/v2/session/advance", null);
                    } else {
                        full.confirmed("skip", "POST", "/api/v2/session/advance");
                    }
                }
            }

            PlasmaComponents.Button {
                visible: full.active
                icon.name: "media-playback-stop"
                text: full.confirm === "stop" ? i18n("Really stop?") : i18n("Stop")
                onClicked: full.confirmed("stop", "DELETE", "/api/v2/session")
            }

            PlasmaComponents.Button {
                visible: !root.localMode && full.session !== null && !full.active
                icon.name: full.showStart ? "go-previous" : "list-add"
                text: full.showStart ? i18n("Back") : i18n("New session")
                onClicked: {
                    full.showStart = !full.showStart;
                    root.loadProfiles();
                }
            }

            PlasmaComponents.Button {
                visible: root.localMode
                icon.name: "view-refresh"
                text: i18n("Reset")
                onClicked: root.resetLocal()
            }
        }
    }
}
