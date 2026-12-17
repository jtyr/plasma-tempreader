import QtQuick
import QtMultimedia

import org.kde.kirigami as Kirigami
import org.kde.notification
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

import "../code/format.js" as Fmt

PlasmoidItem {
    id: root

    readonly property string serverUrl: Plasmoid.configuration.serverUrl.replace(/\/+$/, "")
    readonly property bool localMode: Plasmoid.configuration.mode === "local"
    readonly property double localThreshold: Plasmoid.configuration.localThreshold
    readonly property string widgetLabel: Plasmoid.configuration.widgetLabel
    readonly property string iconPath: Qt.resolvedUrl("../icons/tempreader.svg").toString()

    // The session view from the server, or null.
    property var session: null
    // When the session was received (ms), to count the timers on.
    property double receivedAt: 0
    // The session history as [ms, temp, stage].
    property var points: []
    property string historyId: ""
    property var profiles: []
    // The latest temperature (NaN if unknown).
    property double temp: NaN
    property string sensorId: ""
    property bool online: false
    property string error: ""
    // The current time, updated every second for the countdowns.
    property double now: Date.now()

    // The log entries already seen (to notify only the new ones).
    property string seenId: ""
    property int seenCount: 0

    // Local mode: 1 heating, -1 cooling, 0 not known yet.
    property int localDirection: 0
    property bool localReached: false

    readonly property bool active: Fmt.active(session)
    readonly property string stateKind: {
        if (!online) {
            return "offline";
        }
        if (localMode) {
            return localReached ? "ok" : "none";
        }
        if (!session) {
            return "none";
        }
        if (session.status === "finished") {
            return "ok";
        }
        if (!active) {
            return "none";
        }
        return Fmt.stageKind(session, session.stage);
    }
    readonly property bool attention: !localMode && session !== null
        && (session.needsAck || session.status === "waiting" || session.sensorLost === true)

    function kindColor(kind) {
        switch (kind) {
        case "heat":
            return "#e0522f";
        case "hold":
            return "#d99a1c";
        case "cool":
            return "#3a8ee6";
        case "time":
            return "#9a7ad8";
        case "ok":
            return Kirigami.Theme.positiveTextColor;
        case "offline":
            return Kirigami.Theme.disabledTextColor;
        default:
            return Kirigami.Theme.textColor;
        }
    }

    function request(method, path, body, callback) {
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE) {
                return;
            }
            let data = null;
            try {
                data = JSON.parse(xhr.responseText);
            } catch (e) {
                data = null;
            }
            callback(xhr.status, data);
        };
        xhr.open(method, root.serverUrl + path);
        if (body !== null) {
            xhr.setRequestHeader("Content-Type", "application/json");
        }
        xhr.send(body === null ? null : JSON.stringify(body));
    }

    // Runs a session command and shows the failure, if any.
    function command(method, path, body) {
        request(method, path, body, function (status, data) {
            if (status >= 200 && status < 300) {
                root.error = "";
                root.setSession(data);
            } else {
                root.error = data && data.error ? data.error : i18n("The server is not reachable.");
            }
        });
    }

    function start(body) {
        command("POST", "/api/v2/session", body);
    }

    function poll() {
        if (localMode) {
            pollLocal();
            return;
        }
        request("GET", "/api/v2/session", null, function (status, data) {
            if (status === 200) {
                root.online = true;
                root.setSession(data);
            } else if (status === 404) {
                root.online = true;
                root.setSession(null);
                root.pollSensor();
            } else {
                root.online = false;
            }
        });
    }

    function pollSensor() {
        const id = Plasmoid.configuration.sensor;
        const path = id ? "/api/v2/sensors/" + id : "/api/v2/sensors";
        request("GET", path, null, function (status, data) {
            if (status !== 200 || !data) {
                return;
            }
            const r = data.sensors ? data.sensors.find(s => s.temp !== undefined) : data;
            if (r) {
                root.temp = r.temp;
                root.sensorId = r.id;
            }
        });
    }

    function setSession(v) {
        const changed = (v ? v.id : "") !== (session ? session.id : "");
        session = v;
        receivedAt = Date.now();
        if (v && v.temp !== undefined) {
            temp = v.temp;
            sensorId = v.sensor;
        }
        if (changed) {
            points = [];
            historyId = "";
            if (v) {
                loadHistory();
            }
        }
        notifyNew();
    }

    function loadHistory() {
        if (!session) {
            return;
        }
        const id = session.id;
        request("GET", "/api/v2/session/history", null, function (status, data) {
            if (status === 200 && data && root.session && root.session.id === id) {
                root.points = data.points;
                root.historyId = id;
            }
        });
    }

    function loadProfiles() {
        request("GET", "/api/v2/profiles", null, function (status, data) {
            if (status === 200 && data) {
                root.profiles = data.profiles;
            }
        });
    }

    // Sends the notifications of the new log entries. The entries present
    // when the widget starts are not notified.
    function notifyNew() {
        if (!session) {
            return;
        }
        const log = session.log;
        if (session.id !== seenId) {
            const fresh = seenId !== "" || Date.now() - Fmt.ms(session.started) < 10000;
            seenCount = fresh ? 0 : log.length;
            seenId = session.id;
        }
        for (let i = seenCount; i < log.length; i++) {
            const e = log[i];
            if (!e.notify) {
                continue;
            }
            let title = session.profile.name;
            if (["start", "done", "stop"].indexOf(e.kind) < 0) {
                title += " · " + session.profile.stages[e.stage].name;
            }
            notify(title, e.message, e.priority, e.ack === true, e.advance === true);
            if (["alert", "info", "wait", "done", "sensor"].indexOf(e.kind) >= 0) {
                playSound();
            }
        }
        seenCount = log.length;
    }

    function notify(title, text, priority, ack, advance) {
        if (!Plasmoid.configuration.notificationsEnabled) {
            return;
        }
        const urgency = {
            urgent: Notification.CriticalUrgency,
            high: Notification.HighUrgency,
            low: Notification.LowUrgency,
            min: Notification.LowUrgency,
        }[priority] || Notification.NormalUrgency;
        const n = notificationComponent.createObject(root, { title: title, text: text, urgency: urgency });
        const actions = [];
        if (advance) {
            const a = actionComponent.createObject(n, { label: i18n("Next stage") });
            a.activated.connect(() => root.command("POST", "/api/v2/session/advance", null));
            actions.push(a);
        }
        if (ack) {
            const a = actionComponent.createObject(n, { label: i18n("Acknowledge") });
            a.activated.connect(() => root.command("POST", "/api/v2/session/ack", null));
            actions.push(a);
            n.flags = Notification.Persistent;
        }
        n.actions = actions;
        const open = actionComponent.createObject(n, { label: i18n("Open") });
        open.activated.connect(() => root.expanded = true);
        n.defaultAction = open;
        n.sendEvent();
    }

    function playSound() {
        if (Plasmoid.configuration.soundEnabled) {
            sound.play();
        }
    }

    // Local mode: alert once the temperature crosses the threshold, in the
    // direction it moved from the first reading.
    function pollLocal() {
        let id = Plasmoid.configuration.sensor;
        if (!id) {
            request("GET", "/tempreader/api/v1.0/sensors", null, function (status, data) {
                root.online = status === 200;
                if (status === 200 && data && data.sensors.length > 0) {
                    root.readLocal(data.sensors[0]);
                }
            });
            return;
        }
        readLocal(id);
    }

    function readLocal(id) {
        request("GET", "/tempreader/api/v1.0/sensors/" + id, null, function (status, data) {
            root.online = status === 200;
            if (status !== 200 || !data) {
                return;
            }
            root.temp = data.temp;
            root.sensorId = id;
            const threshold = Plasmoid.configuration.localThreshold;
            if (root.localDirection === 0) {
                root.localDirection = data.temp < threshold ? 1 : -1;
            }
            if (!root.localReached && (root.localDirection > 0 ? data.temp >= threshold : data.temp <= threshold)) {
                root.localReached = true;
                root.notify(i18n("Temp Reader"), i18n("Reached %1 °C.", Fmt.temp(threshold)), "high", false, false);
                root.playSound();
            }
        });
    }

    function resetLocal() {
        localDirection = 0;
        localReached = false;
        sound.stop();
        poll();
    }

    Plasmoid.icon: iconPath
    toolTipMainText: {
        if (localMode) {
            return i18n("Threshold %1 °C", Fmt.temp(Plasmoid.configuration.localThreshold));
        }
        return session ? session.profile.name : i18n("Temp Reader");
    }
    toolTipSubText: {
        const t = isNaN(temp) ? "--" : temp.toFixed(1) + " °C";
        if (!online) {
            return i18n("The server is not reachable.");
        }
        if (localMode) {
            return t + (localReached ? " · " + i18n("reached") : "");
        }
        if (!session) {
            return t;
        }
        const st = session.profile.stages[session.stage];
        return t + "\n" + st.name + ": " + Fmt.focus(session, receivedAt, now);
    }

    compactRepresentation: CompactRepresentation {}
    fullRepresentation: FullRepresentation {}

    onExpandedChanged: {
        if (expanded && !localMode) {
            loadProfiles();
            loadHistory();
        }
    }
    onServerUrlChanged: {
        session = null;
        points = [];
        poll();
    }
    onLocalModeChanged: {
        resetLocal();
    }

    Timer {
        interval: Plasmoid.configuration.pollInterval * 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.poll()
    }

    // The countdowns and the history while the popup is open.
    Timer {
        interval: 1000
        repeat: true
        running: root.active
        onTriggered: root.now = Date.now()
    }

    Timer {
        interval: 15000
        repeat: true
        running: root.expanded && root.active
        onTriggered: root.loadHistory()
    }

    SoundEffect {
        id: sound

        source: Plasmoid.configuration.soundUrl || Qt.resolvedUrl("../sounds/notif.wav")
        loops: Plasmoid.configuration.soundLoops
    }

    Component {
        id: notificationComponent

        Notification {
            componentName: "plasma_workspace"
            eventId: "notification"
            iconName: root.iconPath.replace(/^file:\/\//, "")
            autoDelete: true
        }
    }

    Component {
        id: actionComponent

        NotificationAction {}
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Open the web app")
            icon.name: "internet-web-browser"
            visible: !root.localMode
            onTriggered: Qt.openUrlExternally(root.serverUrl + "/")
        },
        PlasmaCore.Action {
            text: i18n("Reset the threshold alert")
            icon.name: "view-refresh"
            visible: root.localMode
            onTriggered: root.resetLocal()
        }
    ]
}
