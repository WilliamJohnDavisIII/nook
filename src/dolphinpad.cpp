#include "dolphinpad.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSaveFile>
#include <QTextStream>

const QString DolphinPad::KeyboardDevice = QStringLiteral("XInput2/0/Virtual core pointer");

namespace {
QString quoted(const char *control) {
    return QStringLiteral("`%1`").arg(QLatin1String(control));
}

QStringList readLines(const QString &path) {
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
        return {};
    QStringList lines;
    QTextStream stream(&file);
    while (!stream.atEnd())
        lines << stream.readLine();
    return lines;
}

bool writeLines(const QString &path, const QStringList &lines) {
    QDir().mkpath(QFileInfo(path).absolutePath());
    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text))
        return false;
    file.write(lines.join('\n').toUtf8() + '\n');
    return file.commit();
}

// The file with one section's lines swapped for these, everything else kept.
QStringList withSection(const QStringList &lines, const QString &section, const QStringList &body) {
    const QString header = "[" + section + "]";
    QStringList result;
    bool inside = false;
    bool placed = false;
    for (const auto &line : lines) {
        const QString trimmed = line.trimmed();
        if (trimmed.startsWith('[')) {
            inside = trimmed == header;
            if (inside) {
                result << header << body;
                placed = true;
                continue;
            }
        }
        if (!inside)
            result << line;
    }
    if (!placed)
        result = QStringList{header} + body + result;
    return result;
}

// Writes the section unless someone has mapped it already. True if written.
bool mapSection(const QString &path, const QString &section, const QStringList &body) {
    const QString device = DolphinPad::deviceIn(path, section);
    if (!device.isEmpty() && device != DolphinPad::KeyboardDevice)
        return false;
    const QString backup = path + ".before-nook";
    if (QFileInfo::exists(path) && !QFileInfo::exists(backup))
        QFile::copy(path, backup);
    return writeLines(path, withSection(readLines(path), section, body));
}
}

QString DolphinPad::deviceIn(const QString &iniPath, const QString &section) {
    const QString header = "[" + section + "]";
    bool inside = false;
    for (const auto &line : readLines(iniPath)) {
        const QString trimmed = line.trimmed();
        if (trimmed.startsWith('[')) {
            if (inside)
                return {};
            inside = trimmed == header;
            continue;
        }
        if (inside && trimmed.startsWith("Device")) {
            const int equals = trimmed.indexOf('=');
            if (equals > 0 && trimmed.left(equals).trimmed() == "Device")
                return trimmed.mid(equals + 1).trimmed();
        }
    }
    return {};
}

// Buttons go by where they sit, not what they're labelled, so a GameCube game
// feels the same on any pad: the bottom button is A, the left one B.
QStringList DolphinPad::gameCubeLines(const QString &device) {
    return {
        "Device = " + device,
        "Buttons/A = " + quoted("Button S"),
        "Buttons/B = " + quoted("Button W"),
        "Buttons/X = " + quoted("Button E"),
        "Buttons/Y = " + quoted("Button N"),
        "Buttons/Z = " + quoted("Shoulder R"),
        "Buttons/Start = " + quoted("Start"),
        "Main Stick/Up = " + quoted("Left Y-"),
        "Main Stick/Down = " + quoted("Left Y+"),
        "Main Stick/Left = " + quoted("Left X-"),
        "Main Stick/Right = " + quoted("Left X+"),
        "C-Stick/Up = " + quoted("Right Y-"),
        "C-Stick/Down = " + quoted("Right Y+"),
        "C-Stick/Left = " + quoted("Right X-"),
        "C-Stick/Right = " + quoted("Right X+"),
        "Triggers/L = " + quoted("Trigger L"),
        "Triggers/R = " + quoted("Trigger R"),
        "Triggers/L-Analog = " + quoted("Trigger L"),
        "Triggers/R-Analog = " + quoted("Trigger R"),
        "D-Pad/Up = " + quoted("Pad N"),
        "D-Pad/Down = " + quoted("Pad S"),
        "D-Pad/Left = " + quoted("Pad W"),
        "D-Pad/Right = " + quoted("Pad E"),
    };
}

// A Wii Remote with a Nunchuk, held as one pad: the left stick is the Nunchuk's,
// the right stick points at the screen, the triggers are Z and B, and the right
// shoulder shakes both.
QStringList DolphinPad::wiiRemoteLines(const QString &device) {
    return {
        "Device = " + device,
        "Buttons/A = " + quoted("Button S"),
        "Buttons/B = " + quoted("Trigger R"),
        "Buttons/1 = " + quoted("Button W"),
        "Buttons/2 = " + quoted("Button N"),
        "Buttons/- = " + quoted("Back"),
        "Buttons/+ = " + quoted("Start"),
        "Buttons/Home = " + quoted("Guide"),
        "D-Pad/Up = " + quoted("Pad N"),
        "D-Pad/Down = " + quoted("Pad S"),
        "D-Pad/Left = " + quoted("Pad W"),
        "D-Pad/Right = " + quoted("Pad E"),
        "IR/Up = " + quoted("Right Y-"),
        "IR/Down = " + quoted("Right Y+"),
        "IR/Left = " + quoted("Right X-"),
        "IR/Right = " + quoted("Right X+"),
        "IR/Recenter = " + quoted("Thumb R"),
        "Shake/X = " + quoted("Shoulder R"),
        "Shake/Y = " + quoted("Shoulder R"),
        "Shake/Z = " + quoted("Shoulder R"),
        "Extension = Nunchuk",
        "Nunchuk/Buttons/C = " + quoted("Shoulder L"),
        "Nunchuk/Buttons/Z = " + quoted("Trigger L"),
        "Nunchuk/Stick/Up = " + quoted("Left Y-"),
        "Nunchuk/Stick/Down = " + quoted("Left Y+"),
        "Nunchuk/Stick/Left = " + quoted("Left X-"),
        "Nunchuk/Stick/Right = " + quoted("Left X+"),
        "Nunchuk/Shake/X = " + quoted("Shoulder R"),
        "Nunchuk/Shake/Y = " + quoted("Shoulder R"),
        "Nunchuk/Shake/Z = " + quoted("Shoulder R"),
    };
}

QStringList DolphinPad::prepare(const QString &configDirectory, const QString &padName) {
    if (padName.isEmpty())
        return {};
    const QString device = "SDL/0/" + padName;
    QStringList written;

    const QString gameCube = configDirectory + "/GCPadNew.ini";
    if (mapSection(gameCube, "GCPad1", gameCubeLines(device)))
        written << gameCube;
    const QString wii = configDirectory + "/WiimoteNew.ini";
    if (mapSection(wii, "Wiimote1", wiiRemoteLines(device)))
        written << wii;

    // The same mappings as profiles, to load from Dolphin's controller window
    // after a change of pad. Kept up to date with whichever pad was here last.
    writeLines(configDirectory + "/Profiles/GCPad/Nook.ini", QStringList{"[Profile]"} + gameCubeLines(device));
    writeLines(configDirectory + "/Profiles/Wiimote/Nook.ini", QStringList{"[Profile]"} + wiiRemoteLines(device));
    return written;
}
