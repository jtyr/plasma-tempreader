import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import QtMultimedia

import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    id: page

    property alias cfg_serverUrl: serverUrl.text
    property alias cfg_sensor: sensor.text
    property alias cfg_pollInterval: pollInterval.value
    property alias cfg_widgetLabel: widgetLabel.text
    property string cfg_mode
    property double cfg_localThreshold
    property alias cfg_notificationsEnabled: notificationsEnabled.checked
    property alias cfg_soundEnabled: soundEnabled.checked
    property alias cfg_soundUrl: soundUrl.text
    property alias cfg_soundLoops: soundLoops.value

    Kirigami.FormLayout {
        QQC2.TextField {
            id: serverUrl

            Kirigami.FormData.label: i18n("Server:")
            Layout.fillWidth: true
            placeholderText: "http://raspberrypi:8000"
        }

        QQC2.TextField {
            id: sensor

            Kirigami.FormData.label: i18n("Sensor:")
            Layout.fillWidth: true
            placeholderText: i18n("The session sensor or the first one")
        }

        QQC2.SpinBox {
            id: pollInterval

            Kirigami.FormData.label: i18n("Update every:")
            from: 1
            to: 60
            textFromValue: (value, locale) => i18np("%1 second", "%1 seconds", value)
            valueFromText: (text, locale) => parseInt(text)
        }

        QQC2.TextField {
            id: widgetLabel

            Kirigami.FormData.label: i18n("Label:")
            Layout.fillWidth: true
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.RadioButton {
            Kirigami.FormData.label: i18n("Mode:")
            text: i18n("Follow the session on the server")
            checked: page.cfg_mode !== "local"
            onToggled: page.cfg_mode = "session"
        }

        QQC2.RadioButton {
            id: localMode

            text: i18n("Alert at a local threshold (needs only the v1 API)")
            checked: page.cfg_mode === "local"
            onToggled: page.cfg_mode = "local"
        }

        QQC2.TextField {
            Kirigami.FormData.label: i18n("Threshold (°C):")
            enabled: localMode.checked
            text: String(page.cfg_localThreshold)
            inputMethodHints: Qt.ImhFormattedNumbersOnly
            validator: DoubleValidator {
                bottom: -55
                top: 125
                notation: DoubleValidator.StandardNotation
            }
            onTextEdited: {
                if (acceptableInput) {
                    page.cfg_localThreshold = Number(text.replace(",", "."));
                }
            }
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.CheckBox {
            id: notificationsEnabled

            Kirigami.FormData.label: i18n("Alerts:")
            text: i18n("Show desktop notifications")
        }

        QQC2.CheckBox {
            id: soundEnabled

            text: i18n("Play a sound")
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Sound file:")
            enabled: soundEnabled.checked

            QQC2.TextField {
                id: soundUrl

                Layout.fillWidth: true
                placeholderText: i18n("The default sound")
            }

            QQC2.Button {
                icon.name: "document-open"
                text: i18n("Browse…")
                onClicked: fileDialog.open()
            }

            QQC2.Button {
                icon.name: "media-playback-start"
                text: i18n("Play")
                onClicked: preview.play()
            }
        }

        QQC2.SpinBox {
            id: soundLoops

            Kirigami.FormData.label: i18n("Repeat:")
            enabled: soundEnabled.checked
            from: 1
            to: 100
            textFromValue: (value, locale) => i18np("%1 time", "%1 times", value)
            valueFromText: (text, locale) => parseInt(text)
        }
    }

    FileDialog {
        id: fileDialog

        title: i18n("Choose a sound")
        nameFilters: [i18n("WAV files (*.wav)")]
        onAccepted: soundUrl.text = selectedFile.toString()
    }

    SoundEffect {
        id: preview

        source: soundUrl.text || Qt.resolvedUrl("../sounds/notif.wav")
    }
}
