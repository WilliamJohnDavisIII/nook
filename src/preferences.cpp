#include "preferences.h"

#include <QDir>
#include <QProcess>
#include <QStandardPaths>

namespace {
bool desktopWantsReducedMotion() {
    if (!qEnvironmentVariableIsEmpty("NOOK_REDUCED_MOTION"))
        return qEnvironmentVariable("NOOK_REDUCED_MOTION") != "0";
    const QString gsettings = QStandardPaths::findExecutable("gsettings");
    if (gsettings.isEmpty())
        return false;
    QProcess process;
    process.start(gsettings, {"get", "org.gnome.desktop.interface", "enable-animations"});
    if (!process.waitForFinished(500)) {
        process.kill();
        process.waitForFinished(200);
        return false;
    }
    return process.exitCode() == 0 && process.readAllStandardOutput().trimmed() == "false";
}
}

Preferences::Preferences(const QString &gamesRoot, const QString &settingsPath, QObject *parent)
    : QObject(parent), m_gamesRoot(gamesRoot), m_settings(std::make_unique<QSettings>(settingsPath, QSettings::IniFormat)),
      m_reducedMotion(desktopWantsReducedMotion()) {}

QString Preferences::roomSound() const {
    // Before there was rain, there was only music, on or off.
    const QString before = m_settings->value("music/enabled", false).toBool() ? "music" : "quiet";
    const QString sound = m_settings->value("room/sound", before).toString();
    if (sound == "music" && musicUrl().isEmpty())
        return "quiet";
    return QStringList{"rain", "music"}.contains(sound) ? sound : "quiet";
}

void Preferences::setRoomSound(const QString &sound) {
    if (sound == roomSound())
        return;
    m_settings->setValue("room/sound", sound);
    m_settings->sync();
    emit roomSoundChanged();
}

QString Preferences::nextRoomSound() const {
    const QString now = roomSound();
    if (now == "quiet")
        return "rain";
    if (now == "rain")
        return musicUrl().isEmpty() ? "quiet" : "music";
    return "quiet";
}

bool Preferences::lampOn() const {
    return m_settings->value("room/lamp", true).toBool();
}

void Preferences::setLampOn(bool on) {
    if (on == lampOn())
        return;
    m_settings->setValue("room/lamp", on);
    m_settings->sync();
    emit lampChanged();
}

bool Preferences::hintsShown() const {
    return m_settings->value("room/hints", true).toBool();
}

void Preferences::setHintsShown(bool shown) {
    if (shown == hintsShown())
        return;
    m_settings->setValue("room/hints", shown);
    m_settings->sync();
    emit hintsChanged();
}

bool Preferences::rumble() const {
    return m_settings->value("pad/rumble", true).toBool();
}

QUrl Preferences::musicUrl() const {
    const auto files = QDir(musicFolder()).entryInfoList({"*.mp3", "*.ogg", "*.opus", "*.flac", "*.m4a", "*.wav"},
                                                         QDir::Files, QDir::Name);
    return files.isEmpty() ? QUrl() : QUrl::fromLocalFile(files.first().absoluteFilePath());
}
