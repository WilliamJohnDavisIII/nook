#pragma once

#include <QString>
#include <QStringList>

// Dolphin starts with its controllers on the keyboard and mouse, which leaves a
// GameCube or Wii game unplayable from the couch. Before one starts, Nook puts
// the controller in their place, but only where nobody has mapped anything yet.
class DolphinPad {
public:
    // What Dolphin has on its first controller until someone maps it.
    static const QString KeyboardDevice;

    // Maps the pad SDL calls `padName` in Dolphin's config folder, for the
    // GameCube pad and the Wii Remote with its Nunchuk. A file already mapped to
    // anything but the keyboard is left alone; the first time Nook writes one,
    // the original is kept beside it as <file>.before-nook. Returns the files
    // written. With no pad, writes nothing.
    static QStringList prepare(const QString &configDirectory, const QString &padName);

    // The mappings, as the lines of an INI section, without its header.
    static QStringList gameCubeLines(const QString &device);
    static QStringList wiiRemoteLines(const QString &device);

    // The section's first Device line, or empty if the file or section isn't there.
    static QString deviceIn(const QString &iniPath, const QString &section);
};
