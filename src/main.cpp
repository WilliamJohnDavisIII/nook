// Nook — a calm little drawer for your retro games.

#include <QCommandLineParser>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QIcon>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QStandardPaths>
#include <QTextStream>
#include <QUrl>

#include <atomic>
#include <execinfo.h>
#include <fcntl.h>
#include <unistd.h>

#include "artwork.h"
#include "gamepad.h"
#include "launcher.h"
#include "library.h"
#include "preferences.h"
#include "season.h"
#include "sounds.h"
#include "theme.h"
#include "translator.h"
#include "wrapfilm.h"

namespace {
QString gamesRoot() {
    const QString override = qEnvironmentVariable("NOOK_GAMES_DIR");
    return override.isEmpty() ? QDir::homePath() + "/Games" : override;
}

QString artCache() {
    return QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + "/art";
}

QString statePath(const QString &file) {
    const QString override = qEnvironmentVariable("NOOK_STATE_DIR");
    const QString base = override.isEmpty() ? QDir::homePath() + "/.local/state/nook" : override;
    QDir().mkpath(base);
    return base + "/" + file;
}

// A socket that closes while Qt still watches it sends its thread round and
// round, warning each time: a million lines in a few seconds, and the drawer
// stops answering. That happened once (2026-12-19) and nobody saw who closed
// it. So: write down who is involved, say it once, and park a pipe that never
// speaks on the dead number, which gives the thread something quiet to wait on.
QtMessageHandler previousHandler = nullptr;
QString troubleLog;

void quietDeadSockets(QtMsgType type, const QMessageLogContext &context, const QString &message) {
    static std::atomic<int> seen{0};
    if (!message.startsWith(QLatin1String("QSocketNotifier:"))) {
        previousHandler(type, context, message);
        return;
    }
    const int count = ++seen;
    if (count <= 3) {
        previousHandler(type, context, message);
        if (FILE *log = fopen(troubleLog.toLocal8Bit().constData(), "a")) {
            fprintf(log, "\n%s nook %s\n%s\n", qPrintable(QDateTime::currentDateTime().toString(Qt::ISODate)),
                    qPrintable(QCoreApplication::applicationVersion()), qPrintable(message));
            fflush(log);
            void *frames[48];
            backtrace_symbols_fd(frames, backtrace(frames, 48), fileno(log));
            fclose(log);
        }
    }
    static const QLatin1String invalid("Invalid socket ");
    const qsizetype at = message.indexOf(invalid);
    if (at < 0)
        return;
    const int dead = QStringView(message).mid(at + invalid.size()).split(u' ').value(0).toInt();
    if (dead <= 2 || fcntl(dead, F_GETFD) != -1)
        return;
    int quiet[2];
    if (pipe2(quiet, O_CLOEXEC) != 0)
        return;
    // The writing end stays open and unused, so the reading end never wakes.
    dup3(quiet[0], dead, O_CLOEXEC);
    if (quiet[0] != dead)
        close(quiet[0]);
}

// Reports every game and whether it can start, without opening a window.
int runCheck(bool asJson) {
    Library library(gamesRoot(), statePath("state.ini"));
    const LaunchPaths paths = Launcher::defaultPaths(gamesRoot());

    // Only what's already here: a check doesn't go and fetch anything.
    const Artwork artwork(gamesRoot(), artCache());
    int withArt = 0, notFound = 0;

    QJsonArray games;
    int problems = 0;
    for (const auto &game : library.all()) {
        const bool hasArt = !artwork.cached(game.system, game.baseName).isEmpty();
        withArt += hasArt;
        notFound += !hasArt && artwork.knownMissing(game.system, game.baseName);
        const LaunchPlan plan = Launcher::plan(game.system, library.launchPathFor(game.path), paths);
        problems += plan.problem.isEmpty() ? 0 : 1;
        games.append(QJsonObject{{"title", game.title},
                                 {"system", game.system},
                                 {"path", game.path},
                                 {"command", QJsonValue::fromVariant(QStringList{plan.program} + plan.arguments)},
                                 {"problem", plan.problem}});
    }

    QTextStream out(stdout);
    if (asJson) {
        out << QJsonDocument(QJsonObject{{"games", games},
                                         {"problems", problems},
                                         {"art", QJsonObject{{"have", withArt}, {"notFound", notFound},
                                                             {"waiting", int(games.size()) - withArt - notFound}}}})
                   .toJson();
    } else {
        out << games.size() << " games, " << problems << " with problems\n";
        out << "Box art: " << withArt << " of " << games.size() << " (" << notFound << " not found, "
            << games.size() - withArt - notFound << " waiting)\n";
        for (const auto &value : std::as_const(games)) {
            const QJsonObject game = value.toObject();
            out << "  [" << game["system"].toString() << "] " << game["title"].toString();
            if (!game["problem"].toString().isEmpty())
                out << " -- " << game["problem"].toString();
            out << "\n";
        }
    }
    return problems == 0 ? 0 : 1;
}
}

int main(int argc, char *argv[]) {
    const QStringList raw = [&] {
        QStringList list;
        for (int i = 1; i < argc; ++i)
            list << QString::fromLocal8Bit(argv[i]);
        return list;
    }();
    const bool check = raw.contains("check");
    if (check)
        qputenv("QT_QPA_PLATFORM", "offscreen");

    QGuiApplication app(argc, argv);
    app.setApplicationName("nook");
    app.setApplicationVersion("0.6.0");

    // Matches the window to nook.desktop, so the compositor (Wayland app_id)
    // and the launcher pick up the installed icon.
    app.setDesktopFileName("nook");
    app.setWindowIcon(QIcon::fromTheme("nook"));

    QCommandLineParser parser;
    parser.setApplicationDescription("A calm little drawer for your retro games.");
    parser.addHelpOption();
    parser.addVersionOption();
    QCommandLineOption windowed("windowed", "Open in a window rather than fullscreen.");
    QCommandLineOption json("json", "With check: print the report as JSON.");
    parser.addOption(windowed);
    parser.addOption(json);
    parser.addPositionalArgument("check", "List every game and whether it can start, then exit.", "[check]");
    parser.process(app);

    if (check)
        return runCheck(parser.isSet(json));

    troubleLog = statePath("trouble.log");
    previousHandler = qInstallMessageHandler(quietDeadSockets);

    QQuickStyle::setStyle("Material");
    qmlRegisterType<WrapFilm>("Nook", 1, 0, "WrapFilm");

    // Installed before anything is translated, and every qsTr() binding is
    // re-evaluated when the Omarchy language changes.
    Translator translator;
    app.installTranslator(&translator);

    Theme theme;
    const QString root = gamesRoot();
    const QString cache = artCache();
    Artwork artwork(root, cache);
    Library library(root, statePath("state.ini"), &artwork);
    Launcher launcher(Launcher::defaultPaths(root));
    Preferences preferences(root, statePath("settings.ini"));
    Gamepad gamepad;
    gamepad.setRumbleEnabled(preferences.rumble());
    app.installEventFilter(&gamepad);
    Sounds sounds;
    Season season(QDateTime::fromString(qEnvironmentVariable("NOOK_DATE"), Qt::ISODate));

    QFile retroarchConfig(QDir::homePath() + "/.config/retroarch/retroarch.cfg");
    if (retroarchConfig.open(QIODevice::ReadOnly | QIODevice::Text))
        library.takeRuntimeLogs(Launcher::runtimeLogFolder(QString::fromUtf8(retroarchConfig.readAll()), QDir::homePath()));

    QObject::connect(&launcher, &Launcher::runningChanged, &gamepad, [&] { gamepad.setGameRunning(launcher.running()); });
    launcher.setPadName(gamepad.sdlName());
    QObject::connect(&gamepad, &Gamepad::connectedChanged, &launcher, [&] { launcher.setPadName(gamepad.sdlName()); });

    QQmlApplicationEngine engine;
    QObject::connect(&translator, &Translator::changed, &engine, &QQmlEngine::retranslate);
    auto *context = engine.rootContext();
    context->setContextProperty("translator", &translator);
    context->setContextProperty("theme", &theme);
    context->setContextProperty("library", &library);
    context->setContextProperty("launcher", &launcher);
    context->setContextProperty("gamepad", &gamepad);
    context->setContextProperty("preferences", &preferences);
    context->setContextProperty("sounds", &sounds);
    context->setContextProperty("season", &season);
    context->setContextProperty("startWindowed", parser.isSet(windowed));
    engine.load(QUrl("qrc:/Main.qml"));
    if (engine.rootObjects().isEmpty())
        return 1;

    return app.exec();
}
