#pragma once

#include <QObject>
#include <QSettings>
#include <QUrl>
#include <memory>

// The drawer's few personal touches: the lamp, what's heard in the room, and whether things move.
class Preferences : public QObject {
    Q_OBJECT
    // rain, music or quiet.
    Q_PROPERTY(QString roomSound READ roomSound WRITE setRoomSound NOTIFY roomSoundChanged)
    Q_PROPERTY(bool lampOn READ lampOn WRITE setLampOn NOTIFY lampChanged)
    Q_PROPERTY(bool hintsShown READ hintsShown WRITE setHintsShown NOTIFY hintsChanged)
    Q_PROPERTY(QUrl musicUrl READ musicUrl NOTIFY roomSoundChanged)
    Q_PROPERTY(QString musicFolder READ musicFolder CONSTANT)
    Q_PROPERTY(bool reducedMotion READ reducedMotion CONSTANT)

public:
    explicit Preferences(const QString &gamesRoot, const QString &settingsPath, QObject *parent = nullptr);

    QString roomSound() const;
    void setRoomSound(const QString &sound);
    // The one after this. Music is left out while there's none to play.
    Q_INVOKABLE QString nextRoomSound() const;
    bool lampOn() const;
    void setLampOn(bool on);
    // The tags with the buttons on them, until they're put away.
    bool hintsShown() const;
    void setHintsShown(bool shown);
    QUrl musicUrl() const;
    QString musicFolder() const { return m_gamesRoot + "/music"; }
    bool reducedMotion() const { return m_reducedMotion; }
    // Off with rumble=false under [pad] in settings.ini.
    bool rumble() const;

signals:
    void roomSoundChanged();
    void lampChanged();
    void hintsChanged();

private:
    QString m_gamesRoot;
    std::unique_ptr<QSettings> m_settings;
    bool m_reducedMotion = false;
};
