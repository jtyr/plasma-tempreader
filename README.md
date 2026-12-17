# plasma-tempreader

KDE Plasma 6 widget for the [tempreader](https://github.com/jtyr/tempreader)
server. It shows the temperature of a DS18B20 sensor in the panel and follows
the progress of the profile session running on the server (e.g. making
yoghurt): the current stage, the countdowns, the time estimates and the chart.
The alerts of the session are shown as desktop notifications with an optional
sound.

![Popup](images/popup.png)

The panel shows the temperature in the colour of the current stage (heating,
holding, cooling or a timer) and a dot for each stage of the profile. It
blinks when the session needs attention (a repeating alert to acknowledge, a
stage waiting for confirmation or a lost sensor).

![Panel](images/panel.png)

## Features

- Follows the session of the tempreader server (API v2): the stage, the
  countdowns, the forecast and the expected finish time.
- Desktop notifications for the session alerts with the _Acknowledge_ and the
  _Next stage_ actions.
- Starts a profile or a quick threshold session from the popup, skips a stage
  and stops the session.
- Local threshold mode for servers with only the API v1: the widget alerts
  once the temperature crosses the threshold.

## Installation

Download the `.plasmoid` file of the [latest
release](https://github.com/jtyr/plasma-tempreader/releases/latest) and
install it:

```shell
kpackagetool6 --type Plasma/Applet --install plasma-tempreader-*.plasmoid
```

Upgrade it with `--upgrade` instead of `--install`. Then add the _Temp Reader_
widget to the panel or the desktop.

To install it from the source code:

```shell
git clone https://github.com/jtyr/plasma-tempreader.git
cd plasma-tempreader
task install
```

The version 2 is a new widget for Plasma 6. The settings of the version 1
(Plasma 5) are not migrated, so configure the widget again after the upgrade.

## Configuration

| Option       | Description                                                           |
| ------------ | --------------------------------------------------------------------- |
| Server       | URL of the tempreader server (e.g. `https://tempreader.example.com`). |
| Sensor       | Sensor ID to show when no session runs (default: the first sensor).   |
| Update every | How often the widget reads the server (default: 2 seconds).           |
| Label        | Text shown above the temperature in the panel.                        |
| Mode         | Follow the session on the server, or alert at a local threshold.      |
| Threshold    | Temperature of the local threshold alert (local mode only).           |
| Alerts       | Show desktop notifications and play a sound.                          |
| Sound file   | WAV file to play instead of the default sound.                        |
| Repeat       | How many times to play the sound.                                     |

A middle click on the widget (or _Reset the threshold alert_ in its context
menu) re-arms the local threshold alert.

## Development

The project uses [Task](https://taskfile.dev) for local commands:

```shell
# List all tasks
task
# Lint the QML files (Qt 6 qmllint)
task lint
# Run the widget in plasmoidviewer
task run
# Build the .plasmoid archive into dist/
task build
# Run all pre-commit hooks
task pre-commit
```

The [pre-commit](https://pre-commit.com) hooks run the linters and the Bats
tests of the build script:

```shell
pre-commit install
```

The commit messages and the pull request titles follow the [Conventional
Commits](https://www.conventionalcommits.org). Merging a pull request into
the `main` branch creates a new release with the `.plasmoid` file.

## License

MIT

## Author

Jiri Tyr
