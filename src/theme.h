#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QProcess>
#include <QTimer>
#include <QVariantMap>

class Theme : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString accent READ accent NOTIFY changed)
    Q_PROPERTY(QString accentForeground READ accentForeground NOTIFY changed)
    Q_PROPERTY(int radius READ radius NOTIFY changed)
    Q_PROPERTY(QString background READ background NOTIFY changed)
    Q_PROPERTY(QString surface READ surface NOTIFY changed)
    Q_PROPERTY(QString foreground READ foreground NOTIFY changed)
    Q_PROPERTY(QString muted READ muted NOTIFY changed)
    Q_PROPERTY(bool dark READ dark NOTIFY changed)
    // The bookcase in this theme: its kind of wood and paint, and how it takes the light.
    Q_PROPERTY(QVariantMap finish READ finish NOTIFY changed)

public:
    explicit Theme(const QString &currentDirectory = {}, QObject *parent = nullptr, const QString &hyprctl = {});
    ~Theme() override;

    QString accent() const { return m_accent; }
    QString accentForeground() const;
    int radius() const { return m_radius; }
    QString background() const { return m_background; }
    QString surface() const { return m_surface; }
    QString foreground() const { return m_foreground; }
    QString muted() const { return m_muted; }
    bool dark() const { return m_dark; }
    QVariantMap finish() const { return m_finish; }
    // The one made for a theme by that name, or one worked out from the palette.
    static QVariantMap finishFor(const QString &name, const QString &background, bool dark);

    static QString readAccent(const QString &path);
    static QString readColor(const QString &contents, const QString &key, const QString &fallback);

signals:
    void changed();

private:
    void reload();
    void refreshRounding();

    QString m_directory;
    QString m_accent = "#FFD60A";
    QString m_background = "#0e0e10";
    QString m_surface = "#18181c";
    QString m_foreground = "#f2f0ea";
    QString m_muted = "#8a8a90";
    bool m_dark = true;
    QVariantMap m_finish;
    QFileSystemWatcher m_watcher;
    QTimer m_debounce;
    QString m_hyprctl;
    int m_radius = 0;
    QProcess m_roundingProcess;
    QTimer m_roundingPoll, m_roundingTimeout;
};
