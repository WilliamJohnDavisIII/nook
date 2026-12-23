// Theme watching follows Omacut (MIT, David Heinemeier Hansson).
#include "theme.h"

#include <QColor>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QVector4D>
#include <algorithm>
#include <limits>
#include <cmath>

Theme::Theme(const QString &directory, QObject *parent, const QString &hyprctl)
    : QObject(parent),
      m_directory(directory.isEmpty() ? QDir::homePath() + "/.local/state/omarchy/current" : directory) {
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(80);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { m_debounce.start(); });
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this] { m_debounce.start(); });
    connect(&m_debounce, &QTimer::timeout, this, &Theme::reload);

    // Corners follow Hyprland's effective rounding, which themes and personal
    // overrides can both set, so ask hyprctl rather than reading its config.
    // Without Hyprland the corners stay sharp, like Omarchy's default.
    m_hyprctl = !hyprctl.isEmpty() ? hyprctl
              : directory.isEmpty() && !qEnvironmentVariableIsEmpty("HYPRLAND_INSTANCE_SIGNATURE")
                  ? QStandardPaths::findExecutable("hyprctl") : QString();
    m_roundingTimeout.setSingleShot(true);
    m_roundingTimeout.setInterval(500);
    connect(&m_roundingTimeout, &QTimer::timeout, &m_roundingProcess, &QProcess::kill);
    connect(&m_roundingProcess, &QProcess::errorOccurred, this, [this] { m_roundingTimeout.stop(); });
    connect(&m_roundingProcess, &QProcess::finished, this, [this](int code, QProcess::ExitStatus status) {
        m_roundingTimeout.stop();
        const auto value = QJsonDocument::fromJson(m_roundingProcess.readAllStandardOutput()).object().value("int");
        if (code != 0 || status != QProcess::NormalExit || !value.isDouble() || value.toInt(-1) < 0)
            return;
        if (value.toInt() != m_radius) {
            m_radius = value.toInt();
            emit changed();
        }
    });
    m_roundingPoll.setInterval(1000);
    connect(&m_roundingPoll, &QTimer::timeout, this, &Theme::refreshRounding);
    if (!m_hyprctl.isEmpty())
        m_roundingPoll.start();
    reload();
}

Theme::~Theme() {
    if (m_roundingProcess.state() != QProcess::NotRunning) {
        m_roundingProcess.kill();
        m_roundingProcess.waitForFinished(1000);
    }
}

void Theme::refreshRounding() {
    if (m_hyprctl.isEmpty() || m_roundingProcess.state() != QProcess::NotRunning)
        return;
    m_roundingProcess.start(m_hyprctl, {"-j", "getoption", "decoration:rounding"});
    m_roundingTimeout.start();
}

QString Theme::readAccent(const QString &path) {
    QFile file(path);
    if (file.open(QIODevice::ReadOnly)) {
        const QRegularExpression expression(R"re(^\s*accent\s*=\s*["'](#[0-9a-fA-F]{6})["'])re",
                                            QRegularExpression::MultilineOption);
        const auto match = expression.match(QString::fromUtf8(file.readAll()));
        if (match.hasMatch())
            return match.captured(1);
    }
    return "#FFD60A";
}

QString Theme::readColor(const QString &contents, const QString &key, const QString &fallback) {
    const QRegularExpression expression(QStringLiteral(R"re(^\s*%1\s*=\s*["'](#[0-9a-fA-F]{6})["'])re").arg(key),
                                        QRegularExpression::MultilineOption);
    const auto match = expression.match(contents);
    return match.hasMatch() ? match.captured(1) : fallback;
}

// Black or white, whichever reads on the accent (WCAG relative luminance).
QString Theme::accentForeground() const {
    const QColor c(m_accent);
    auto linear = [](double v) { return v <= .04045 ? v / 12.92 : std::pow((v + .055) / 1.055, 2.4); };
    const double luminance = .2126 * linear(c.redF()) + .7152 * linear(c.greenF()) + .0722 * linear(c.blueF());
    return luminance > .179 ? "black" : "white";
}

QVariantMap Theme::finishFor(const QString &name, const QString &background, bool dark) {
    static const QJsonObject known = [] {
        QFile file(":/room/finishes.json");
        return file.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(file.readAll()).object() : QJsonObject();
    }();
    const auto finishes = known["finishes"].toObject();
    if (finishes.isEmpty())
        return {};
    auto colour = [](const QJsonValue &value) {
        const auto a = value.toArray();
        return QVector4D(a[0].toDouble(), a[1].toDouble(), a[2].toDouble(), 1);
    };
    auto linear = [](double v) { return v <= .04045 ? v / 12.92 : std::pow((v + .055) / 1.055, 2.4); };

    QString picture = name;
    QVector4D wall;
    if (finishes.contains(name)) {
        wall = colour(finishes[name].toObject()["wall"]);
    } else {
        // Painted the theme's own background, but never so dark that the room is lost, nor
        // so bright that the games are. The light comes from the finish nearest to it.
        const QColor c(background);
        wall = QVector4D(linear(c.redF()), linear(c.greenF()), linear(c.blueF()), 1);
        const float luminance = .2126f * wall.x() + .7152f * wall.y() + .0722f * wall.z();
        const float wanted = std::clamp(luminance, dark ? .012f : .3f, dark ? .16f : .78f);
        for (int i = 0; i < 3; ++i)
            wall[i] = luminance > .0005f ? wall[i] * wanted / luminance : wanted;
        // Nobody paints a bookcase pure blue: greyed until it could be paint.
        const float most = std::max({wall.x(), wall.y(), wall.z()}), limit = std::min(.9f, wanted * 3.2f);
        if (most > limit)
            for (int i = 0; i < 3; ++i)
                wall[i] = wanted + (wall[i] - wanted) * (limit - wanted) / (most - wanted);
        float nearest = std::numeric_limits<float>::max();
        for (auto it = finishes.begin(); it != finishes.end(); ++it) {
            const auto finish = it.value().toObject();
            if (finish["room"].toInt() != (dark ? 1 : 0))
                continue;
            const auto other = colour(finish["wall"]);
            float distance = 0;
            for (int i = 0; i < 3; ++i)
                distance += std::pow(std::cbrt(wall[i]) - std::cbrt(other[i]), 2.f);
            if (distance < nearest) {
                nearest = distance;
                picture = it.key();
            }
        }
    }
    const auto finish = finishes[picture].toObject();
    return {{"picture", picture},
            {"room", finish["room"].toInt()},
            {"pale", colour(finish["pale"])},
            {"dark", colour(finish["dark"])},
            {"wool", colour(finish["wool"]) * 2},
            {"wall", wall},
            {"light", known["mixes"].toObject()[finish["mix"].toString()].toObject().toVariantMap()}};
}

void Theme::reload() {
    refreshRounding();
    const auto paths = m_watcher.files() + m_watcher.directories();
    if (!paths.isEmpty())
        m_watcher.removePaths(paths);

    // A theme switch replaces symlinks and files, so watch the parents too and
    // re-arm after every change. Watching the nearest existing ancestor means
    // installing Omarchy later works without restarting the app.
    QString ancestor = m_directory;
    while (!QFileInfo::exists(ancestor) && ancestor != "/")
        ancestor = QFileInfo(ancestor).absolutePath();
    QStringList candidates{ancestor, QFileInfo(ancestor).absolutePath(), m_directory,
                           m_directory + "/theme", m_directory + "/theme/colors.toml", m_directory + "/theme.name"};
    candidates.removeDuplicates();
    for (const auto &path : candidates)
        if (QFileInfo::exists(path))
            m_watcher.addPath(path);

    // The drawer fills the whole screen, so it takes the theme's full palette
    // and its light or dark mode, not just the accent.
    QString contents;
    QFile colors(m_directory + "/theme/colors.toml");
    if (colors.open(QIODevice::ReadOnly))
        contents = QString::fromUtf8(colors.readAll());
    static const QRegularExpression modeLine(R"re(^\s*mode\s*=\s*["'](\w+)["'])re", QRegularExpression::MultilineOption);
    const auto mode = modeLine.match(contents);

    const auto accent = readAccent(m_directory + "/theme/colors.toml");
    const auto background = readColor(contents, "background", "#0e0e10");
    const auto surface = readColor(contents, "dark_background", background);
    const auto foreground = readColor(contents, "foreground", "#f2f0ea");
    const auto muted = readColor(contents, "muted", "#8a8a90");
    const bool dark = mode.hasMatch() ? mode.captured(1) != "light" : QColor(background).lightnessF() < .5;

    QFile nameFile(m_directory + "/theme.name");
    const auto name = nameFile.open(QIODevice::ReadOnly) ? QString::fromUtf8(nameFile.readAll()).trimmed() : QString();
    const auto finish = finishFor(name, background, dark);

    if (finish != m_finish || accent != m_accent || background != m_background || surface != m_surface || foreground != m_foreground
        || muted != m_muted || dark != m_dark) {
        m_accent = accent;
        m_background = background;
        m_surface = surface;
        m_foreground = foreground;
        m_muted = muted;
        m_dark = dark;
        m_finish = finish;
        emit changed();
    }
}
