#pragma once

#include <QElapsedTimer>
#include <QObject>
#include <QProcess>
#include <QTimer>

struct LaunchPlan {
    QString program;
    QStringList arguments;
    // Extra environment variables, as NAME=value.
    QStringList environment;
    // Why this game can't start, in words a person can act on. Empty when it can.
    QString problem;
};

struct LaunchPaths {
    QString gamesRoot;
    QString coreDirectory = "/usr/lib/libretro";
    // Cores built for this machine. One in here is used before the system's.
    QString ownCores;
    QString retroarch;
    QString armsx2;
    QString dolphin;
    // Dolphin's config folder, where Nook maps the pad before a game.
    QString dolphinConfig;
    // RetroArch's folder of per-core option files (…/retroarch/config).
    QString coreOptions;
    // The machine's memory page size; N64 recompilers crash on anything but 4K.
    long pageSize = 4096;
    // What an X11 app must scale itself by to match the screen. 1 unless the
    // compositor hands X11 apps raw pixels on a scaled display.
    double x11Scale = 1;
    // Where RetroArch keeps its note of each PS1 and Dreamcast game's last disc.
    // Empty if unknown.
    QString discRecords;
    QString dreamcastDiscRecords;
};

// Starts a game in the right emulator and watches it until it ends.
class Launcher : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool running READ running NOTIFY runningChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY lastErrorChanged)

public:
    explicit Launcher(const LaunchPaths &paths, QObject *parent = nullptr);
    ~Launcher() override;

    bool running() const { return m_process != nullptr; }
    QString lastError() const { return m_lastError; }

    // Why this game can't start, asked before making a show of loading it. Empty
    // when it can.
    Q_INVOKABLE QString preflight(const QString &system, const QString &path) const;
    // The same, showing the reason as an error. True when the game can start.
    Q_INVOKABLE bool ready(const QString &system, const QString &path);
    // The emulator that plays a system here, by name.
    Q_INVOKABLE QString emulatorFor(const QString &system) const;
    Q_INVOKABLE bool launch(const QString &system, const QString &path);
    // Has RetroArch start this playlist on a disc, by the same note it writes
    // itself on the way out. It keeps the disc order, and with it the memory card.
    Q_INVOKABLE void startOnDisc(const QString &playlist, int index, const QString &discFile, const QString &system = "ps1");
    Q_INVOKABLE void stop();
    Q_INVOKABLE void clearError();
    // The connected pad, by SDL's name for it, to map in Dolphin. Empty: none.
    void setPadName(const QString &name) { m_padName = name; }

    static LaunchPlan plan(const QString &system, const QString &path, const LaunchPaths &paths);
    static LaunchPaths defaultPaths(const QString &gamesRoot);
    static QString discRecordFolder(const QString &retroarchConfig, const QString &home, const QString &core = "Beetle PSX HW");
    // Sets the N64 core's options to ones that run here, where they're unset or
    // still on the core's own defaults: those ask for desktop OpenGL, which
    // RetroArch on ARM Linux lacks, and a CPU recompiler that crashes on 16K
    // pages. Anything else someone chose is kept. Returns whether it wrote.
    static bool prepareN64(const QString &optionsFile, long pageSize);
    // Where RetroArch notes how long each game has been played.
    static QString runtimeLogFolder(const QString &retroarchConfig, const QString &home);
    static double x11ScaleFor(double screenScale, const QByteArray &zeroScalingOption);
    // Picked out so tests can pin down the rule for what counts as a failed launch.
    static bool isFailedStart(qint64 elapsedMs, int exitCode, QProcess::ExitStatus status, bool stopRequested);

signals:
    void runningChanged();
    void lastErrorChanged();
    // The game got going: it lasted past the point where a bad start shows, or
    // was closed on purpose before that. Once per game.
    void opened();
    // Time spent in the game, a minute at a time and the rest at the end, so
    // losing power loses little.
    void played(qint64 seconds);

private:
    void countTime();
    void signalGroup(int signal);
    void setError(const QString &error);

    LaunchPaths m_paths;
    QString m_padName;
    QString m_lastError;
    QProcess *m_process = nullptr;
    QElapsedTimer m_elapsed;
    QTimer m_killTimer;
    QTimer m_openedTimer, m_minute;
    bool m_opened = false;
    qint64 m_counted = 0;
    bool m_stopRequested = false;
};
