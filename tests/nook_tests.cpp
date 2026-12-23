#include <QJsonArray>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QImage>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QVector4D>
#include <QtTest>

#include "artwork.h"
#include "dolphinpad.h"
#include "filmsheet.h"
#include "gamepad.h"
#include "launcher.h"
#include "library.h"
#include "preferences.h"
#include "season.h"
#include "sounds.h"
#include "theme.h"
#include "translator.h"

class NookTests : public QObject {
    Q_OBJECT

private slots:
    void titlesReadLikeTitles()
    {
        QCOMPARE(Library::cleanTitle("Secret Garden, The (USA) [!]"), QString("The Secret Garden"));
        QCOMPARE(Library::cleanTitle("Moon_River_Racer"), QString("Moon River Racer"));
        QCOMPARE(Library::cleanTitle("Harbor Lights (USA) (Disc 2)"), QString::fromUtf8("Harbor Lights · Disc 2"));
        QCOMPARE(Library::cleanTitle("Plain Name"), QString("Plain Name"));
        QCOMPARE(Library::cleanTitle("Live A Live English v2.00"), QString("Live A Live"));
        QCOMPARE(Library::cleanTitle("Learning English"), QString("Learning English"));
        QCOMPARE(Library::cleanTitle("Mother 3 English Patch v1.3"), QString("Mother 3"));
    }

    void thumbnailNamesFollowTheServersRules()
    {
        const auto names = Library::thumbnailCandidates("Star: Fox & Friends (USA) (Rev 1) [!]");
        QCOMPARE(names.first(), QString("Star_ Fox _ Friends (USA) (Rev 1) [!]"));
        QVERIFY(names.contains("Star_ Fox _ Friends (USA) (Rev 1)"));
        QVERIFY(names.contains("Star_ Fox _ Friends (USA)"));
        QVERIFY(Library::thumbnailCandidates("Hand Named").contains("Hand Named (USA)"));
    }

    void oneGameShowsUpOnce()
    {
        QTemporaryDir dir;
        write(dir.filePath("Game (Track 1).bin"), "x");
        write(dir.filePath("Game (Track 2).bin"), "x");
        write(dir.filePath("Game.cue"), "FILE \"Game (Track 1).bin\" BINARY\nFILE \"Game (Track 2).bin\" BINARY\n");
        write(dir.filePath("Solo.iso"), "x");
        write(dir.filePath("notes.txt"), "x");
        const auto found = Library::scanFolder(dir.path(), {"cue", "bin", "iso"});
        QCOMPARE(found.size(), 2);
        QVERIFY(found.contains(dir.filePath("Game.cue")));
        QVERIFY(found.contains(dir.filePath("Solo.iso")));
    }

    void playlistsHideTheirDiscs()
    {
        QTemporaryDir dir;
        write(dir.filePath("Saga (Disc 1).chd"), "x");
        write(dir.filePath("Saga (Disc 2).chd"), "x");
        write(dir.filePath("Saga.m3u"), "Saga (Disc 1).chd\nSaga (Disc 2).chd\n");
        const auto found = Library::scanFolder(dir.path(), {"m3u", "chd"});
        QCOMPARE(found, QStringList{dir.filePath("Saga.m3u")});
    }

    void looseDiscsBecomeOneGame()
    {
        const auto games = Library::groupDiscs({"/g/Saga (USA) (Disc 2).rvz", "/g/Saga (USA) (Disc 1).rvz", "/g/Solo.rvz",
                                                "/g/Lone (Disc 1).rvz", "/g/Copy (Disc 1).iso", "/g/Copy (Disc 1).rvz",
                                                "/g/Copy (Disc 2).rvz", "/h/Saga (USA) (Disc 3).rvz"});
        QVERIFY(games.contains(QStringList({"/g/Saga (USA) (Disc 1).rvz", "/g/Saga (USA) (Disc 2).rvz"})));
        QVERIFY(games.contains(QStringList{"/g/Solo.rvz"}));
        QVERIFY(games.contains(QStringList{"/g/Lone (Disc 1).rvz"}));
        // Another folder is another game, and duplicates of a disc stay as they are.
        QVERIFY(games.contains(QStringList{"/h/Saga (USA) (Disc 3).rvz"}));
        QVERIFY(games.contains(QStringList{"/g/Copy (Disc 2).rvz"}));
        QCOMPARE(games.size(), 7);
    }

    void discsInFoldersOfTheirOwnAreStillASet()
    {
        const QStringList discs{"/g/Saga (Disc 1)/Saga (Disc 1).cue", "/g/Saga (Disc 2)/Saga (Disc 2).cue"};
        QVERIFY(Library::groupDiscs(discs + QStringList{"/g/Other (Disc 2)/Other (Disc 2).cue"}).contains(discs));
        // Nothing else in the way of folders is looked through.
        QCOMPARE(Library::groupDiscs({"/g/One/Saga (Disc 1).cue", "/g/Two/Saga (Disc 2).cue"}).size(), 2);
    }

    void segaGamesAreFoundAndStartOnAnyDisc()
    {
        QTemporaryDir games, state;
        for (const char *disc : {"1", "2"}) {
            const QString name = QStringLiteral("Skies (Disc %1)").arg(QLatin1String(disc));
            QDir(games.path()).mkpath("roms/dreamcast/" + name);
            write(games.filePath("roms/dreamcast/" + name + "/" + name + ".cue"), ("FILE \"" + name + " (Track 1).bin\" BINARY\n").toUtf8());
            write(games.filePath("roms/dreamcast/" + name + "/" + name + " (Track 1).bin"), "x");
        }
        QDir(games.path()).mkpath("roms/genesis");
        write(games.filePath("roms/genesis/Force.md"), "x");
        // A disc image's tracks aren't games, and nor is an arcade zip.
        write(games.filePath("roms/dreamcast/track03.bin"), "x");
        write(games.filePath("roms/dreamcast/arcade.zip"), "x");
        Library library(games.path(), state.filePath("s.ini"));
        QCOMPARE(library.shelfOrder(), (QStringList{"genesis", "dreamcast"}));
        library.setShelf("dreamcast");
        QCOMPARE(library.rowCount(), 1);
        const QVariantMap game = library.gameAt(0);
        QCOMPARE(game.value("title").toString(), QString("Skies"));
        QCOMPARE(game.value("discs").toInt(), 2);
        // The list keeps its order whichever disc it starts on.
        QFile playlist(library.launchPathFor(game.value("path").toString(), 1));
        QVERIFY(playlist.open(QIODevice::ReadOnly));
        QVERIFY(playlist.readLine().contains("(Disc 1)"));

        QTemporaryDir saves;
        LaunchPaths paths;
        paths.dreamcastDiscRecords = saves.path();
        Launcher(paths).startOnDisc("/state/Skies.m3u", 1, "/g/Skies (Disc 2).cue", "dreamcast");
        QVERIFY(QFile::exists(saves.filePath("Skies.ldci")));
    }

    void aCoreBuiltHereIsUsedFirst()
    {
        QTemporaryDir root;
        QDir(root.path()).mkpath("system");
        QDir(root.path()).mkpath("own");
        write(root.filePath("system/flycast_libretro.so"), "x");
        write(root.filePath("game.cdi"), "x");
        LaunchPaths paths;
        paths.gamesRoot = root.path();
        paths.retroarch = "/usr/bin/retroarch";
        paths.coreDirectory = root.filePath("system");
        paths.ownCores = root.filePath("own");
        QCOMPARE(Launcher::plan("dreamcast", root.filePath("game.cdi"), paths).arguments.value(2), root.filePath("system/flycast_libretro.so"));
        write(root.filePath("own/flycast_libretro.so"), "x");
        QCOMPARE(Launcher::plan("dreamcast", root.filePath("game.cdi"), paths).arguments.value(2), root.filePath("own/flycast_libretro.so"));
    }

    void aDiscSetIsOneGameThatBootsAnyDisc()
    {
        QTemporaryDir games, state;
        QDir(games.path()).mkpath("roms/gc");
        QDir(games.path()).mkpath("roms/ps1");
        QDir(games.path()).mkpath("roms/ps2");
        const QString one = games.filePath("roms/gc/Saga (USA) (Disc 1).rvz");
        const QString two = games.filePath("roms/gc/Saga (USA) (Disc 2).rvz");
        const QString quest = games.filePath("roms/ps1/Quest (Disc 1).chd");
        const QString questTwo = games.filePath("roms/ps1/Quest (Disc 2).chd");
        const QString epic = games.filePath("roms/ps2/Epic (Disc 1).iso");
        const QString epicTwo = games.filePath("roms/ps2/Epic (Disc 2).iso");
        for (const auto &file : {one, two, quest, questTwo, epic, epicTwo})
            write(file, "x");
        const QString statePath = state.filePath("state.ini");
        {
            // Played back when each disc was its own entry.
            Library before(games.path(), statePath);
            before.markPlayed(one);
        }

        Library library(games.path(), statePath);
        QCOMPARE(library.total(), 3);
        library.setShelf("gc");
        QCOMPARE(library.rowCount(), 1);
        QCOMPARE(library.gameAt(0)["title"].toString(), QString("Saga"));
        QCOMPARE(library.gameAt(0)["discs"].toInt(), 2);
        QVERIFY(library.gameAt(0)["lastPlayed"].toLongLong() > 0);

        const auto contents = [](const QString &path) {
            QFile file(path);
            return file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.readAll()) : QString();
        };
        // Dolphin boots whatever's listed first, and finds the rest when asked.
        const QString first = library.launchPathFor(one);
        QVERIFY(first.startsWith(state.path()));
        QCOMPARE(QFileInfo(first).fileName(), QString("Saga (USA) (Disc 1).m3u"));
        QCOMPARE(contents(first), one + "\n" + two + "\n");
        QCOMPARE(contents(library.launchPathFor(one, 1)), two + "\n" + one + "\n");
        QCOMPARE(QDir(games.filePath("roms/gc")).entryList(QDir::Files).size(), 2);

        // RetroArch's order never moves: it's told the disc another way.
        QCOMPARE(contents(library.launchPathFor(quest, 1)), quest + "\n" + questTwo + "\n");

        // ARMSX2 takes the disc itself.
        QCOMPARE(library.launchPathFor(epic, 1), epicTwo);
        QCOMPARE(library.launchPathFor(epic), epic);

        // PPSSPP can't read a playlist either, so a PSP disc goes as itself.
        QDir(games.path()).mkpath("roms/psp");
        const QString umd = games.filePath("roms/psp/Tale (Disc 1).iso");
        const QString umdTwo = games.filePath("roms/psp/Tale (Disc 2).iso");
        write(umd, "x");
        write(umdTwo, "x");
        library.rescan();
        QCOMPARE(library.launchPathFor(umd, 1), umdTwo);

        // The disc you chose is the one you come back to.
        library.markPlayed(epic, 1);
        QCOMPARE(library.launchPathFor(epic), epicTwo);
        library.setShelf("ps2");
        QCOMPARE(library.gameAt(0)["lastDisc"].toInt(), 1);
    }

    void retroArchIsToldWhichDiscByItsOwnNote()
    {
        QCOMPARE(Launcher::discRecordFolder("savefile_directory = \"~/saves\"\nsort_savefiles_enable = \"true\"\n", "/home/a"),
                 QString("/home/a/saves/Beetle PSX HW"));
        QCOMPARE(Launcher::discRecordFolder("savefile_directory = \"/s\"\nsort_savefiles_enable = \"false\"\n", "/home/a"), QString("/s"));
        QCOMPARE(Launcher::discRecordFolder("savefile_directory = \"default\"\n", "/home/a"), QString());
        QCOMPARE(Launcher::discRecordFolder("", "/home/a"), QString());

        QTemporaryDir saves;
        LaunchPaths paths;
        paths.discRecords = saves.path();
        Launcher launcher(paths);
        launcher.startOnDisc("/state/Saga (USA).m3u", 2, "/g/Saga (Disc 3).chd");
        QFile record(saves.filePath("Saga (USA).ldci"));
        QVERIFY(record.open(QIODevice::ReadOnly));
        const QJsonObject note = QJsonDocument::fromJson(record.readAll()).object();
        QCOMPARE(note["image_index"].toInt(), 2);
        QCOMPARE(note["image_path"].toString(), QString("/g/Saga (Disc 3).chd"));
    }

    void playlistsCountTheirDiscs()
    {
        QTemporaryDir games, state;
        QDir(games.path()).mkpath("roms/ps1");
        write(games.filePath("roms/ps1/Saga (Disc 1).cue"), "x");
        write(games.filePath("roms/ps1/Saga (Disc 2).cue"), "x");
        const QString list = games.filePath("roms/ps1/Saga.m3u");
        write(list, "Saga (Disc 1).cue\nSaga (Disc 2).cue\n");
        Library library(games.path(), state.filePath("s.ini"));
        QCOMPARE(library.rowCount(), 1);
        QCOMPARE(library.gameAt(0)["discs"].toInt(), 2);
        QCOMPARE(library.launchPathFor(list), list);
        QCOMPARE(library.launchPathFor(list, 1), list);
    }

    void libraryScansFiltersAndRemembers()
    {
        QTemporaryDir games, state;
        QDir(games.path()).mkpath("roms/snes");
        QDir(games.path()).mkpath("roms/ps2");
        QDir(games.path()).mkpath("roms/gc");
        QDir(games.path()).mkpath("roms/wii");
        QDir(games.path()).mkpath("roms/nes");
        // A Wii file in the GameCube folder isn't a GameCube game.
        write(games.filePath("roms/gc/Stray.wbfs"), "x");
        // Disk sides of one Famicom Disk System game aren't discs to group.
        write(games.filePath("roms/nes/Quest (Disk 1 Side A).fds"), "x");
        write(games.filePath("roms/nes/Quest (Disk 2 Side B).fds"), "x");
        write(games.filePath("roms/wii/Party.wbfs"), "x");
        const QString apple = games.filePath("roms/snes/Apple.sfc");
        write(apple, "x");
        write(games.filePath("roms/snes/Zebra.sfc"), "x");
        write(games.filePath("roms/ps2/Mango.iso"), "x");

        const QString statePath = state.filePath("state.ini");
        {
            Library library(games.path(), statePath);
            QCOMPARE(library.total(), 6);
            QVERIFY(!library.shelfOrder().contains("gc"));
            library.setShelf("wii");
            QCOMPARE(library.rowCount(), 1);
            library.setShelf("nes");
            QCOMPARE(library.rowCount(), 2);
            QCOMPARE(library.gameAt(0)["discs"].toInt(), 1);
            library.setShelf("ps2");
            QCOMPARE(library.rowCount(), 1);
            QCOMPARE(library.gameAt(0)["title"].toString(), QString("Mango"));
            library.setShelf("snes");
            QCOMPARE(library.gameAt(0)["title"].toString(), QString("Apple"));
            library.markPlayed(games.filePath("roms/snes/Zebra.sfc"));
        }
        // The shelf you were on, and what you played, are both remembered.
        Library reopened(games.path(), statePath);
        QCOMPARE(reopened.shelf(), QString("snes"));
        reopened.setShelf("recent");
        QCOMPARE(reopened.gameAt(0)["title"].toString(), QString("Zebra"));
        QVERIFY(reopened.gameAt(0)["lastPlayed"].toLongLong() > 0);
    }

    void bookcaseShelvesInOrder()
    {
        QTemporaryDir games, state;
        {
            // Nothing anywhere: no shelves, and nowhere to go.
            Library empty(games.path(), state.filePath("e.ini"));
            QCOMPARE(empty.shelf(), QString());
            QVERIFY(empty.shelves().isEmpty());
            QVERIFY(!empty.stepShelf(1));
            QVERIFY(!empty.stepFamily(1));
        }

        for (const char *folder : {"roms/ps2", "roms/snes", "roms/gba"})
            QDir(games.path()).mkpath(folder);
        write(games.filePath("roms/ps2/C.iso"), "x");
        write(games.filePath("roms/snes/A.sfc"), "x");
        write(games.filePath("roms/gba/B.gba"), "x");
        Library library(games.path(), state.filePath("s.ini"));

        // Nothing played yet: no Recently played, and consoles in the table's order.
        QCOMPARE(library.shelfOrder(), (QStringList{"snes", "gba", "ps2"}));
        QCOMPARE(library.shelf(), QString("snes"));
        QCOMPARE(library.shelfLabel(), QString("SNES"));

        // Played once, it gets a shelf of its own at the top.
        library.markPlayed(games.filePath("roms/gba/B.gba"));
        QCOMPARE(library.shelfOrder(), (QStringList{"recent", "snes", "gba", "ps2"}));
        QCOMPARE(library.shelves().first().toMap()["family"].toString(), QString("recent"));

        // At most ten, newest first.
        QDir(games.path()).mkpath("roms/nes");
        for (int i = 0; i < 12; ++i)
            write(games.filePath(QStringLiteral("roms/nes/Game %1.nes").arg(i, 2, 10, QChar('0'))), "x");
        library.rescan();
        for (int i = 0; i < 12; ++i) {
            QTest::qWait(2);
            library.markPlayed(games.filePath(QStringLiteral("roms/nes/Game %1.nes").arg(i, 2, 10, QChar('0'))));
        }
        library.setShelf("recent");
        QCOMPARE(library.rowCount(), Library::RecentLimit);
        QCOMPARE(library.gameAt(0)["title"].toString(), QString("Game 11"));
    }

    void shelvesGoRound()
    {
        QTemporaryDir games, state;
        for (const char *folder : {"roms/snes", "roms/n64", "roms/ps2"})
            QDir(games.path()).mkpath(folder);
        write(games.filePath("roms/snes/A.sfc"), "x");
        write(games.filePath("roms/n64/B.z64"), "x");
        write(games.filePath("roms/ps2/C.iso"), "x");
        Library library(games.path(), state.filePath("s.ini"));

        QCOMPARE(library.shelf(), QString("snes"));
        QCOMPARE(library.shelfAfter(-1), QString("ps2"));
        QVERIFY(library.stepShelf(1));
        QCOMPARE(library.shelf(), QString("n64"));
        QVERIFY(library.stepShelf(1));
        QCOMPARE(library.shelf(), QString("ps2"));
        QVERIFY(library.stepShelf(1));
        QCOMPARE(library.shelf(), QString("snes"));
        QVERIFY(library.stepShelf(-1));
        QCOMPARE(library.shelf(), QString("ps2"));
        // A shelf that isn't standing can't be chosen.
        library.setShelf("gba");
        QCOMPARE(library.shelf(), QString("ps2"));
    }

    void oneShelfHasNowhereToGo()
    {
        QTemporaryDir games, state;
        QDir(games.path()).mkpath("roms/snes");
        write(games.filePath("roms/snes/A.sfc"), "x");
        Library library(games.path(), state.filePath("s.ini"));
        QCOMPARE(library.shelfAfter(1), QString());
        QCOMPARE(library.familyShelfAfter(-1), QString());
        QVERIFY(!library.stepShelf(1));
        QVERIFY(!library.stepFamily(-1));
    }

    void familyJumpLandsOnFirstShelf()
    {
        QTemporaryDir games, state;
        for (const char *folder : {"roms/snes", "roms/n64", "roms/gb", "roms/ps1", "roms/psp"})
            QDir(games.path()).mkpath(folder);
        write(games.filePath("roms/snes/A.sfc"), "x");
        write(games.filePath("roms/n64/B.z64"), "x");
        write(games.filePath("roms/gb/C.gb"), "x");
        write(games.filePath("roms/ps1/D.chd"), "x");
        write(games.filePath("roms/psp/E.iso"), "x");
        Library library(games.path(), state.filePath("s.ini"));

        library.setShelf("n64");
        QVERIFY(library.stepFamily(1));
        QCOMPARE(library.shelf(), QString("gb"));
        QVERIFY(library.stepFamily(1));
        QCOMPARE(library.shelf(), QString("ps1"));
        QVERIFY(library.stepFamily(1));
        QCOMPARE(library.shelf(), QString("snes"));
        library.setShelf("psp");
        QVERIFY(library.stepFamily(-1));
        QCOMPARE(library.shelf(), QString("gb"));
        QVERIFY(library.stepFamily(-1));
        QCOMPARE(library.shelf(), QString("snes"));
        QVERIFY(library.stepFamily(-1));
        QCOMPARE(library.shelf(), QString("ps1"));
        library.setShelf("snes");

        // Recently played is a family of its own, at the top.
        library.markPlayed(games.filePath("roms/gb/C.gb"));
        QVERIFY(library.stepFamily(-1));
        QCOMPARE(library.shelf(), QString("recent"));
        QVERIFY(library.stepFamily(1));
        QCOMPARE(library.shelf(), QString("snes"));
    }

    void emptiedShelfFallsToNeighbour()
    {
        QTemporaryDir games, state;
        for (const char *folder : {"roms/snes", "roms/n64", "roms/ps2"})
            QDir(games.path()).mkpath(folder);
        write(games.filePath("roms/snes/A.sfc"), "x");
        const QString kart = games.filePath("roms/n64/B.z64");
        write(kart, "x");
        const QString last = games.filePath("roms/ps2/C.iso");
        write(last, "x");
        Library library(games.path(), state.filePath("s.ini"));

        // The one below takes its place...
        library.setShelf("n64");
        QFile::remove(kart);
        library.rescan();
        QCOMPARE(library.shelf(), QString("ps2"));
        // ...or, at the bottom, the one above.
        QFile::remove(last);
        library.rescan();
        QCOMPARE(library.shelf(), QString("snes"));
    }

    void consoleShelvesAreAlphabeticalAndPeekIsLimited()
    {
        QTemporaryDir games, state;
        QDir(games.path()).mkpath("roms/snes");
        for (const char *name : {"Zelda", "Mario", "Axelay"})
            write(games.filePath(QStringLiteral("roms/snes/%1.sfc").arg(QLatin1String(name))), "x");
        Library library(games.path(), state.filePath("s.ini"));
        library.markPlayed(games.filePath("roms/snes/Zelda.sfc"));

        // Playing a game doesn't move it on its console's shelf.
        QCOMPARE(library.gameAt(0)["title"].toString(), QString("Axelay"));
        QCOMPARE(library.gameAt(2)["title"].toString(), QString("Zelda"));

        const QVariantList peek = library.peek("snes", 2);
        QCOMPARE(peek.size(), 2);
        QCOMPARE(peek.first().toMap()["title"].toString(), QString("Axelay"));
        QVERIFY(peek.first().toMap().contains("hue"));
        QCOMPARE(library.peek("recent", 14).size(), 1);
        QVERIFY(library.peek("nes", 14).isEmpty());
        // From where you left it, with its neighbours.
        const QVariantMap first = library.glimpse("snes", QString(), 2);
        QCOMPARE(first["at"].toInt(), 0);
        QCOMPARE(first["games"].toList().first().toMap()["title"].toString(), QString("Axelay"));
        QVERIFY(first["games"].toList().first().toMap().contains("systemLabel"));
        const QString last = library.glimpse("snes", QString(), 99)["games"].toList().last().toMap()["path"].toString();
        const QVariantMap end = library.glimpse("snes", last, 1);
        QCOMPARE(end["games"].toList()[end["at"].toInt()].toMap()["path"].toString(), last);
        QCOMPARE(library.glimpse("nes", QString(), 2)["count"].toInt(), 0);
    }

    void everySystemHasALookAndAHome()
    {
        QTemporaryDir games, state;
        Library library(games.path(), state.filePath("s.ini"));
        QCOMPARE(Library::systems().size(), 14);
        for (const auto &system : Library::systems()) {
            QVERIFY2(!library.look(system.id)["form"].toString().isEmpty(), qPrintable(system.id));
            QVERIFY2(!system.thumbnailSystem.isEmpty(), qPrintable(system.id));
            QVERIFY2(!library.familyOf(system.id).isEmpty(), qPrintable(system.id));
            // Every picture it can ask for is there, in the resources, and the shape it's said to be.
            QFile resources(QStringLiteral(NOOK_SOURCE "/resources.qrc"));
            QVERIFY(resources.open(QIODevice::ReadOnly));
            const QByteArray listed = resources.readAll();
            for (const char *kind : {"", "small"}) {
                const QString art = library.consoleArt(system.id, kind).mid(5);
                const QImage picture(QStringLiteral(NOOK_SOURCE "/") + art);
                QVERIFY2(!picture.isNull(), qPrintable(art));
                QVERIFY2(listed.contains(QString("<file alias=\"%1\">%1</file>").arg(art).toUtf8()), qPrintable(art));
                if (qstrcmp(kind, "small") == 0)
                    continue;
                const double ratio = library.look(system.id)["consoleRatio"].toDouble();
                QVERIFY2(qAbs(ratio - double(picture.height()) / picture.width()) < 0.002, qPrintable(art));
            }
        }
        QCOMPARE(library.consoleArt("nope"), QString());
        QCOMPARE(library.lineup("").size(), 14);
        QCOMPARE(library.lineup("sega").size(), 2);
        QCOMPARE(library.lineup("handheld").size(), 4);
        QCOMPARE(Library::systemById("wii")->thumbnailSystem, QString("Nintendo - Wii"));
        QCOMPARE(Library::systemById("psp")->thumbnailSystem, QString("Sony - PlayStation Portable"));
    }

    void everySystemHasItsLoading()
    {
        QFile table(QStringLiteral(NOOK_SOURCE "/show/shows.js")), resources(QStringLiteral(NOOK_SOURCE "/resources.qrc"));
        QVERIFY(table.open(QIODevice::ReadOnly) && resources.open(QIODevice::ReadOnly));
        const QByteArray listed = resources.readAll(), js = table.readAll();
        const QJsonObject shows = QJsonDocument::fromJson(js.mid(js.indexOf('{'))).object();
        for (const auto &system : Library::systems()) {
            const QJsonObject show = shows[system.id].toObject(), lid = show["lid"].toObject();
            QVERIFY2(!show.isEmpty(), qPrintable(system.id));
            const bool disc = show.contains("disc");
            // It has a disc to put in or a cartridge, and somewhere to put it.
            QVERIFY2(disc != show.contains("game"), qPrintable(system.id));
            QVERIFY2(disc || show.contains("seat"), qPrintable(system.id));
            QCOMPARE(show["game"].toObject()["quads"].toArray().size(), show["game"].toObject()["n"].toInt());
            QStringList pictures{"off", "on"};
            if (show["casts"].toInt()) pictures << "in";
            if (show["front"].toInt()) pictures << "front";
            if (show["press"].toInt()) pictures << "press";
            if (!disc) pictures << "game";
            if (!lid.isEmpty()) pictures << "lid";
            if (!lid.isEmpty() && disc) pictures << "light";
            if (lid["mask"].toInt()) pictures << "mask";
            for (const QString &picture : pictures) {
                const QString path = "show/" + system.id + "-" + picture + ".webp";
                QVERIFY2(QFile::exists(QStringLiteral(NOOK_SOURCE "/") + path), qPrintable(path));
                QVERIFY2(listed.contains(QString("<file alias=\"%1\">%1</file>").arg(path).toUtf8()), qPrintable(path));
            }
        }
    }

    void everySystemHasABoxSide()
    {
        QFile side(QStringLiteral(NOOK_SOURCE "/BoxSpine.qml")), resources(QStringLiteral(NOOK_SOURCE "/resources.qrc"));
        QVERIFY(side.open(QIODevice::ReadOnly) && resources.open(QIODevice::ReadOnly));
        const QString qml = side.readAll(), listed = resources.readAll();
        for (const auto &system : Library::systems())
            QVERIFY2(qml.contains(QRegularExpression("\\n +" + system.id + ": \\{ ")), qPrintable(system.id));
        // Every logo it names is there, and packed.
        auto marks = QRegularExpression("\\[\"([a-z0-9-]+)\", 0\\.").globalMatch(qml);
        int count = 0;
        while (marks.hasNext()) {
            const QString picture = "spines/" + marks.next().captured(1) + ".png";
            QVERIFY2(!QImage(QStringLiteral(NOOK_SOURCE "/") + picture).isNull(), qPrintable(picture));
            QVERIFY2(listed.contains("alias=\"" + picture + "\""), qPrintable(picture));
            ++count;
        }
        QVERIFY(count >= 12);
    }

    void boxSidesTakeTheirColoursFromTheCover()
    {
        QCOMPARE(Library::printedTitle("The Legend of Zelda - Majora's Mask"), QStringList({"The Legend of Zelda", "Majora's Mask"}));
        QCOMPARE(Library::printedTitle("X-Men"), QStringList({"X-Men"}));

        QTemporaryDir root;
        Library library(root.path(), root.filePath("s.ini"));
        // A green cover with yellow lettering, beside a console's grey strip.
        QImage cover(400, 400, QImage::Format_RGB32);
        cover.fill(QColor("#0d4a1c"));
        for (int y = 0; y < 400; ++y)
            for (int x = 0; x < 400; ++x)
                if (x < 80)
                    cover.setPixelColor(x, y, QColor("#c0c0c8"));
                else if (y > 100 && y < 160 && x > 140)
                    cover.setPixelColor(x, y, QColor("#f2d21a"));
        const QString path = root.filePath("cover.png");
        QVERIFY(cover.save(path));
        const QVariantMap colours = library.printed(path, "gb");
        QVERIFY(colours["paper"].value<QColor>().green() > colours["paper"].value<QColor>().red() * 2);
        QVERIFY(colours["ink"].value<QColor>().lightness() > 200);
        const QColor accent = colours["accent"].value<QColor>();
        QVERIFY(accent.red() > 200 && accent.green() > 180 && accent.blue() < 90);
        // With no cover to go by, there's nothing to lend.
        QVERIFY(library.printed("", "gb").isEmpty());
    }

    void launchCommandsPickTheRightEmulator()
    {
        QTemporaryDir root;
        QDir(root.path()).mkpath("cores");
        QDir(root.path()).mkpath("bios/ps2");
        QDir(root.path()).mkpath("bios/dolphin-emu/Sys");
        for (const char *core : {"snes9x", "mednafen_psx_hw", "dolphin", "mesen", "parallel_n64", "gambatte", "mgba",
                                 "melonds", "ppsspp", "genesis_plus_gx", "flycast"})
            write(root.filePath(QStringLiteral("cores/%1_libretro.so").arg(QLatin1String(core))), "x");
        write(root.filePath("bios/scph5501.bin"), "x");
        write(root.filePath("bios/ps2/bios.bin"), QByteArray(4 * 1024 * 1024, 'x'));
        QDir(root.path()).mkpath("bios/PPSSPP");
        write(root.filePath("bios/PPSSPP/ppge_atlas.zim"), "x");
        const QString game = root.filePath("-odd game.iso");
        write(game, "x");

        LaunchPaths paths;
        paths.gamesRoot = root.path();
        paths.coreDirectory = root.filePath("cores");
        paths.retroarch = "/usr/bin/retroarch";
        paths.armsx2 = "/opt/armsx2.AppImage";

        auto snes = Launcher::plan("snes", game, paths);
        QCOMPARE(snes.problem, QString());
        QCOMPARE(snes.program, QString("/usr/bin/retroarch"));
        QCOMPARE(snes.arguments, (QStringList{"-f", "-L", root.filePath("cores/snes9x_libretro.so"), game}));

        auto ps2 = Launcher::plan("ps2", game, paths);
        QCOMPARE(ps2.program, QString("/opt/armsx2.AppImage"));
        // The file name comes after "--", so a dash at its start can't read as an option.
        QCOMPARE(ps2.arguments, (QStringList{"-nogui", "-fullscreen", "--", game}));

        QVERIFY(Launcher::plan("ps1", game, paths).problem.isEmpty());
        QVERIFY(Launcher::plan("gc", game, paths).problem.isEmpty());

        const QList<QPair<QString, QString>> cores{{"nes", "mesen"},     {"n64", "parallel_n64"}, {"gb", "gambatte"},
                                                   {"gbc", "gambatte"},  {"gba", "mgba"},             {"nds", "melonds"},
                                                   {"psp", "ppsspp"},    {"genesis", "genesis_plus_gx"},  {"dreamcast", "flycast"}};
        for (const auto &[system, core] : cores) {
            const auto plan = Launcher::plan(system, game, paths);
            QVERIFY2(plan.problem.isEmpty(), qPrintable(system + ": " + plan.problem));
            QCOMPARE(plan.program, QString("/usr/bin/retroarch"));
            QCOMPARE(plan.arguments, (QStringList{"-f", "-L", root.filePath("cores/" + core + "_libretro.so"), game}));
        }
    }

    void n64GetsOptionsThatRunHereButKeepsChosenOnes()
    {
        QTemporaryDir root;
        const QString opt = root.filePath("ParaLLEl N64/ParaLLEl N64.opt");

        // No file yet: all three are written, the interpreter on 16K pages.
        QVERIFY(Launcher::prepareN64(opt, 16384));
        QString text = QString::fromUtf8(read(opt));
        QVERIFY(text.contains("parallel-n64-gfxplugin = \"parallel\""));
        QVERIFY(text.contains("parallel-n64-rspplugin = \"parallel\""));
        QVERIFY(text.contains("parallel-n64-cpucore = \"cached_interpreter\""));
        QVERIFY(!QFile::exists(opt + ".before-nook"));
        QVERIFY(!Launcher::prepareN64(opt, 16384));

        // The core's own defaults are replaced, other lines and choices kept.
        write(opt, "parallel-n64-gfxplugin = \"auto\"\nparallel-n64-rspplugin = \"hle\"\n"
                   "parallel-n64-cpucore = \"dynamic_recompiler\"\nparallel-n64-screensize = \"640x480\"\n");
        QVERIFY(Launcher::prepareN64(opt, 16384));
        text = QString::fromUtf8(read(opt));
        QVERIFY(text.contains("parallel-n64-gfxplugin = \"parallel\""));
        QVERIFY(text.contains("parallel-n64-rspplugin = \"hle\""));
        QVERIFY(text.contains("parallel-n64-cpucore = \"cached_interpreter\""));
        QVERIFY(text.contains("parallel-n64-screensize = \"640x480\""));
        QVERIFY(QString::fromUtf8(read(opt + ".before-nook")).contains("\"auto\""));

        // On 4K pages the recompiler works, so it stays.
        write(opt, "parallel-n64-gfxplugin = \"parallel\"\nparallel-n64-rspplugin = \"parallel\"\n"
                   "parallel-n64-cpucore = \"dynamic_recompiler\"\n");
        QVERIFY(!Launcher::prepareN64(opt, 4096));
    }

    void standaloneDolphinWinsForGameCube()
    {
        QTemporaryDir root;
        const QString game = root.filePath("game.rvz");
        write(game, "x");
        LaunchPaths paths;
        paths.gamesRoot = root.path();
        paths.dolphin = "/usr/bin/dolphin-emu";
        const auto plan = Launcher::plan("gc", game, paths);
        QCOMPARE(plan.problem, QString());
        QCOMPARE(plan.program, QString("/usr/bin/dolphin-emu"));
        QVERIFY(plan.arguments.contains("--exec=" + game));
        QVERIFY(plan.arguments.contains("--batch"));
        QVERIFY(plan.arguments.contains("--config=Dolphin.Analytics.Enabled=False"));
        QVERIFY(plan.arguments.contains("--config=Dolphin.Interface.ConfirmStop=False"));
        QVERIFY(plan.environment.isEmpty());

        paths.x11Scale = 2;
        QCOMPARE(Launcher::plan("gc", game, paths).environment, QStringList{"QT_SCALE_FACTOR=2"});

        // Wii games go the same way, with the Wii Remote emulated.
        const auto wii = Launcher::plan("wii", game, paths);
        QCOMPARE(wii.program, QString("/usr/bin/dolphin-emu"));
        QVERIFY(wii.arguments.contains("--config=Dolphin.Core.WiimoteSource0=1"));
        QCOMPARE(wii.arguments.last(), "--exec=" + game);
        QVERIFY(!plan.arguments.contains("--config=Dolphin.Core.WiimoteSource0=1"));
    }

    void dolphinOnlyScalesItselfWhenTheCompositorWont()
    {
        QCOMPARE(Launcher::x11ScaleFor(2, R"({"option":"xwayland:force_zero_scaling","int":1,"set":true})"), 2.0);
        QCOMPARE(Launcher::x11ScaleFor(1.5, R"({"int":1})"), 1.5);
        // Without zero scaling the compositor stretches it, and scaling would double up.
        QCOMPARE(Launcher::x11ScaleFor(2, R"({"int":0})"), 1.0);
        QCOMPARE(Launcher::x11ScaleFor(1, R"({"int":1})"), 1.0);
        QCOMPARE(Launcher::x11ScaleFor(2, ""), 1.0);
    }

    void missingPiecesAreExplained()
    {
        QTemporaryDir root;
        const QString game = root.filePath("game.iso");
        write(game, "x");
        LaunchPaths paths;
        paths.gamesRoot = root.path();
        paths.coreDirectory = root.path();
        paths.retroarch = "/usr/bin/retroarch";

        QVERIFY(Launcher::plan("ps2", game, paths).problem.contains("ARMSX2"));
        paths.armsx2 = "/opt/armsx2.AppImage";
        QVERIFY(Launcher::plan("ps2", game, paths).problem.contains("BIOS"));
        QVERIFY(Launcher::plan("snes", game, paths).problem.contains("emulator"));
        QVERIFY(Launcher::plan("snes", root.filePath("gone.sfc"), paths).problem.contains("moved"));

        // Wii has no way in but standalone Dolphin.
        QVERIFY(Launcher::plan("wii", game, paths).problem.contains("Dolphin"));
        write(root.filePath("ppsspp_libretro.so"), "x");
        QVERIFY(Launcher::plan("psp", game, paths).problem.contains("ln -s /usr/share/ppsspp/assets"));
        write(root.filePath("mesen_libretro.so"), "x");
        const QString disk = root.filePath("disk.fds");
        write(disk, "x");
        QVERIFY(Launcher::plan("nes", disk, paths).problem.contains("disksys.rom"));
        write(root.filePath("cart.nes"), "x");
        QVERIFY(Launcher::plan("nes", root.filePath("cart.nes"), paths).problem.isEmpty());
    }

    void dolphinGetsThePadOnlyWhereNobodyMappedOne()
    {
        QTemporaryDir config;
        // Nothing yet: both files are written, and the profiles with them.
        QCOMPARE(DolphinPad::prepare(config.path(), "8BitDo Pro 2").size(), 2);
        QCOMPARE(DolphinPad::deviceIn(config.filePath("GCPadNew.ini"), "GCPad1"), QString("SDL/0/8BitDo Pro 2"));
        QCOMPARE(DolphinPad::deviceIn(config.filePath("WiimoteNew.ini"), "Wiimote1"), QString("SDL/0/8BitDo Pro 2"));
        QVERIFY(QFile::exists(config.filePath("Profiles/Wiimote/Nook.ini")));
        QVERIFY(QFile::exists(config.filePath("Profiles/GCPad/Nook.ini")));
        QVERIFY(!QFile::exists(config.filePath("GCPadNew.ini.before-nook")));

        // Mapped already, if only by Nook: left alone.
        QVERIFY(DolphinPad::prepare(config.path(), "Another Pad").isEmpty());
        QCOMPARE(DolphinPad::deviceIn(config.filePath("GCPadNew.ini"), "GCPad1"), QString("SDL/0/8BitDo Pro 2"));

        // Still on the keyboard: mapped, with the original kept and other sections untouched.
        QTemporaryDir fresh;
        const QString wii = fresh.filePath("WiimoteNew.ini");
        write(wii, "[Wiimote1]\nDevice = " + DolphinPad::KeyboardDevice.toUtf8() + "\nButtons/A = `Click 1`\n"
                   "[Wiimote2]\nDevice = " + DolphinPad::KeyboardDevice.toUtf8() + "\n");
        QVERIFY(DolphinPad::prepare(fresh.path(), "Pad").contains(wii));
        QVERIFY(QFile::exists(wii + ".before-nook"));
        QCOMPARE(DolphinPad::deviceIn(wii, "Wiimote1"), QString("SDL/0/Pad"));
        QCOMPARE(DolphinPad::deviceIn(wii, "Wiimote2"), DolphinPad::KeyboardDevice);
        QFile file(wii);
        QVERIFY(file.open(QIODevice::ReadOnly));
        const QString text = QString::fromUtf8(file.readAll());
        QVERIFY(!text.contains("Click 1"));
        QVERIFY(text.contains("Extension = Nunchuk"));
        QCOMPARE(text.count("[Wiimote1]"), 1);

        // No pad, nothing written.
        QTemporaryDir none;
        QVERIFY(DolphinPad::prepare(none.path(), "").isEmpty());
        QVERIFY(QDir(none.path()).isEmpty());
    }

    void onlyAQuickExitCountsAsAFailedStart()
    {
        QVERIFY(Launcher::isFailedStart(800, 1, QProcess::NormalExit, false));
        QVERIFY(!Launcher::isFailedStart(800, 0, QProcess::NormalExit, false));
        // ARMSX2 can return 1 after a perfectly good session.
        QVERIFY(!Launcher::isFailedStart(600000, 1, QProcess::NormalExit, false));
        QVERIFY(Launcher::isFailedStart(600000, 0, QProcess::CrashExit, false));
        // We asked it to stop, so however it ended isn't a failure.
        QVERIFY(!Launcher::isFailedStart(800, 1, QProcess::CrashExit, true));
    }

    void aRealProcessStartsAndEnds()
    {
        QTemporaryDir root;
        const QString emulator = root.filePath("emulator");
        write(emulator, "#!/bin/sh\nsleep 30\n");
        QVERIFY(QFile::setPermissions(emulator, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner));
        QDir(root.path()).mkpath("bios/ps2");
        write(root.filePath("bios/ps2/bios.bin"), QByteArray(4 * 1024 * 1024, 'x'));
        const QString game = root.filePath("game.iso");
        write(game, "x");

        LaunchPaths paths;
        paths.gamesRoot = root.path();
        paths.armsx2 = emulator;
        Launcher launcher(paths);
        QVERIFY(launcher.launch("ps2", game));
        QTRY_VERIFY(launcher.running());
        QTest::qWait(150);
        // Stopping reaches the whole process group, including the child "sleep".
        launcher.stop();
        QTRY_VERIFY(!launcher.running());
        QCOMPARE(launcher.lastError(), QString());
    }

    void aFailedLaunchExplainsItself()
    {
        QTemporaryDir root;
        const QString emulator = root.filePath("emulator");
        write(emulator, "#!/bin/sh\necho bad memory card >&2\nexit 3\n");
        QVERIFY(QFile::setPermissions(emulator, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner));
        QDir(root.path()).mkpath("bios/ps2");
        write(root.filePath("bios/ps2/bios.bin"), QByteArray(4 * 1024 * 1024, 'x'));
        const QString game = root.filePath("game.iso");
        write(game, "x");

        LaunchPaths paths;
        paths.gamesRoot = root.path();
        paths.armsx2 = emulator;
        Launcher launcher(paths);
        QVERIFY(launcher.launch("ps2", game));
        QTRY_VERIFY(!launcher.running());
        QVERIFY(launcher.lastError().contains("bad memory card"));
    }

    void directionsRepeatAfterADelay()
    {
        InputInterpreter input;
        InputFrame held;
        held.right = true;
        QCOMPARE(input.update(held, 0, false), QStringList{"right"});
        QVERIFY(input.update(held, 200, false).isEmpty());
        QCOMPARE(input.update(held, 400, false), QStringList{"right"});
        QVERIFY(input.update(held, 450, false).isEmpty());
        QCOMPARE(input.update(held, 560, false), QStringList{"right"});
        QVERIFY(input.update(InputFrame{}, 600, false).isEmpty());
    }

    void buttonsFireOncePerPress()
    {
        InputInterpreter input;
        InputFrame south;
        south.south = true;
        QCOMPARE(input.update(south, 0, false), QStringList{"play"});
        QVERIFY(input.update(south, 100, false).isEmpty());
        // Letting go is said too, for the things you do by holding on.
        QCOMPARE(input.update(InputFrame{}, 200, false), QStringList{"playReleased"});
        QVERIFY(input.update(InputFrame{}, 216, false).isEmpty());
        QCOMPARE(input.update(south, 300, false), QStringList{"play"});
        // A game starting under a held button takes the release with it.
        input.update(south, 316, true);
        input.update(south, 332, false);
        QVERIFY(input.update(InputFrame{}, 348, false).isEmpty());
    }

    void shelvesRepeatAndRowsSpeedUp()
    {
        InputInterpreter input;
        InputFrame down;
        down.down = true;
        QCOMPARE(input.update(down, 0, false), QStringList{"shelfDown"});
        QVERIFY(input.update(down, 400, false).isEmpty());
        QCOMPARE(input.update(down, 420, false), QStringList{"shelfDown"});
        QVERIFY(input.update(down, 700, false).isEmpty());
        QCOMPARE(input.update(down, 720, false), QStringList{"shelfDown"});

        InputInterpreter along;
        InputFrame right;
        right.right = true;
        int early = 0, late = 0;
        for (int ms = 0; ms < 3000; ms += 10) {
            const int moves = along.update(right, ms, false).size();
            (ms < 1000 ? early : ms >= 2000 ? late : moves == 0 ? early : late) += ms >= 1000 && ms < 2000 ? 0 : moves;
        }
        QVERIFY(early >= 4);
        QVERIFY(late > early * 2);
    }

    void theStickPicksOneWay()
    {
        QCOMPARE(StickDirection::from(20000, 0, {}).x, 1);
        QCOMPARE(StickDirection::from(15000, 0, {}).x, 0);
        // Once pushed, easing off a little doesn't let go.
        QCOMPARE(StickDirection::from(15000, 0, {1, 0}).x, 1);
        QCOMPARE(StickDirection::from(9000, 0, {1, 0}).x, 0);
        // But that's no help going the other way.
        QCOMPARE(StickDirection::from(-15000, 0, {1, 0}).x, 0);
        const auto corner = StickDirection::from(26000, -21000, {});
        QCOMPARE(corner.x, 1);
        QCOMPARE(corner.y, 0);
        QCOMPARE(StickDirection::from(19000, 30000, {}).y, 1);
    }

    void aGameCountsOnceItsGoing()
    {
        QTemporaryDir root;
        const QString emulator = root.filePath("emulator");
        write(emulator, "#!/bin/sh\nsleep 1.2\nexit 0\n");
        QVERIFY(QFile::setPermissions(emulator, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner));
        QDir(root.path()).mkpath("bios/ps2");
        const QString game = root.filePath("game.iso");
        write(game, "x");
        LaunchPaths paths;
        paths.gamesRoot = root.path();
        paths.armsx2 = emulator;
        Launcher launcher(paths);
        // Said before any show is made of loading it.
        QVERIFY(launcher.preflight("ps2", game).contains("BIOS"));
        write(root.filePath("bios/ps2/bios.bin"), QByteArray(4 * 1024 * 1024, 'x'));
        QCOMPARE(launcher.preflight("ps2", game), QString());

        QSignalSpy opened(&launcher, &Launcher::opened);
        QSignalSpy played(&launcher, &Launcher::played);
        QVERIFY(launcher.launch("ps2", game));
        QTRY_VERIFY(!launcher.running());
        QCOMPARE(opened.size(), 1);
        QCOMPARE(played.size(), 1);
        QCOMPARE(played[0][0].toLongLong(), 1);

        // A start that fails isn't a game played.
        write(emulator, "#!/bin/sh\nexit 3\n");
        QVERIFY(launcher.launch("ps2", game));
        QTRY_VERIFY(!launcher.running());
        QCOMPARE(opened.size(), 1);
        QCOMPARE(played.size(), 1);
    }

    void playTimeAndWrapAreRemembered()
    {
        QTemporaryDir games, state, logs;
        QDir(games.path()).mkpath("roms/snes");
        const QString apple = games.filePath("roms/snes/Apple.sfc");
        write(apple, "x");
        write(games.filePath("roms/snes/Berry.sfc"), "x");
        write(games.filePath("roms/snes/Cherry.sfc"), "x");
        const QString statePath = state.filePath("state.ini");
        {
            Library library(games.path(), statePath);
            QVERIFY(library.gameAt(0)["sealed"].toBool());
            library.markPlayed(apple);
            library.addPlayTime(apple, 60);
            library.addPlayTime(apple, 5);
            QVERIFY(!library.gameAt(0)["sealed"].toBool());
        }
        QDir(logs.path()).mkpath("Snes9x");
        write(logs.filePath("Snes9x/Apple.lrtl"), R"({"runtime": "9:00:00"})");
        write(logs.filePath("Snes9x/Berry.lrtl"), R"({"runtime": "1:02:03"})");
        write(logs.filePath("Snes9x/Cherry.lrtl"), R"({"runtime": "0:00:08"})");
        Library library(games.path(), statePath);
        library.takeRuntimeLogs(logs.path());
        library.setShelf("snes");
        // Time Nook counted itself stands; the log only fills a gap.
        QCOMPARE(library.gameAt(0)["playSeconds"].toLongLong(), 65);
        QCOMPARE(library.gameAt(1)["playSeconds"].toLongLong(), 3723);
        QVERIFY(!library.gameAt(1)["sealed"].toBool());
        // Eight seconds is a test, not a game opened.
        QVERIFY(library.gameAt(2)["sealed"].toBool());
        QCOMPARE(Library::runtimeInLog("{\"runtime\": \"soon\"}"), 0);
        QCOMPARE(Library::runtimeInLog("nonsense"), 0);
        QCOMPARE(Launcher::runtimeLogFolder("runtime_log_directory = \"default\"\nplaylist_directory = \"~/p\"\n", "/home/x"),
                 QString("/home/x/p/logs"));
        QCOMPARE(Launcher::runtimeLogFolder("runtime_log_directory = \"/logs\"\n", "/home/x"), QString("/logs"));
    }

    void favouritesGetTheirOwnShelf()
    {
        QTemporaryDir games, state;
        QDir(games.path()).mkpath("roms/snes");
        QDir(games.path()).mkpath("roms/ps2");
        const QString apple = games.filePath("roms/snes/Apple.sfc");
        const QString mango = games.filePath("roms/ps2/Mango.iso");
        write(apple, "x");
        write(mango, "x");
        const QString statePath = state.filePath("state.ini");
        {
            Library library(games.path(), statePath);
            QCOMPARE(library.shelfOrder(), (QStringList{"snes", "ps2"}));
            QVERIFY(library.toggleFavourite(apple));
            QVERIFY(library.toggleFavourite(mango));
            library.markPlayed(apple);
            QCOMPARE(library.shelfOrder(), (QStringList{"recent", "favourites", "snes", "ps2"}));
        }
        Library library(games.path(), statePath);
        library.setShelf("favourites");
        QCOMPARE(library.rowCount(), 2);
        QCOMPARE(library.shelfLabel(), QString("Favourites"));
        // One jump of the shoulders goes past both of your own shelves.
        QCOMPARE(library.familyShelfAfter(1), QString("snes"));
        QVERIFY(!library.toggleFavourite(apple));
        QCOMPARE(library.rowCount(), 1);
        // With the last one gone, so is the shelf, and you're on the next.
        QVERIFY(!library.toggleFavourite(mango));
        QCOMPARE(library.shelf(), QString("snes"));
        QCOMPARE(library.rowCount(), 1);
    }

    void theYearTurns()
    {
        QCOMPARE(Season::dayOf({2026, 12, 5}), QString("lights"));
        QCOMPARE(Season::dayOf({2026, 12, 31}), QString("fireworks"));
        QCOMPARE(Season::dayOf({2027, 1, 1}), QString("fireworks"));
        QCOMPARE(Season::dayOf({2027, 1, 2}), QString());
        QCOMPARE(Season::dayOf({2026, 10, 31}), QString("halloween"));
        QCOMPARE(Season(QDateTime({2026, 12, 25}, {9, 0})).greeting(), QString("Merry Christmas"));
        QCOMPARE(Season(QDateTime({2026, 7, 4}, {9, 0})).greeting(), QString());
        QCOMPARE(Season::warmthAt({12, 30}), 0.0);
        QVERIFY(Season::warmthAt({18, 45}) > 0.9);
        QCOMPARE(Season::nightAt({12, 0}), 0.0);
        QCOMPARE(Season::nightAt({23, 30}), 1.0);
        QCOMPARE(Season::nightAt({3, 0}), 1.0);
    }

    void aHeldSoundGoesRoundThenFades()
    {
        const QList<qint16> clip{1000, 1000, 1000};
        SoundMixer mixer;
        mixer.add(&clip, true);
        QList<qint16> out(300);
        mixer.mix(out.data(), out.size());
        QCOMPARE(out.last(), qint16(1000));
        mixer.release(&clip);
        mixer.mix(out.data(), out.size());
        QVERIFY(out.last() < 1000 && out.last() > 900);
        QList<qint16> rest(20000);
        mixer.mix(rest.data(), rest.size());
        QCOMPARE(rest.last(), qint16(0));
        QVERIFY(!mixer.ringing());
    }

    void padSendsShelfAndFamilyActions()
    {
        InputInterpreter input;
        InputFrame frame;
        frame.shoulderRight = true;
        QCOMPARE(input.update(frame, 0, false), QStringList{"familyNext"});
        InputFrame down;
        down.down = true;
        QCOMPARE(input.update(down, 100, false), QStringList{"shelfDown"});
        InputFrame up;
        up.up = true;
        QCOMPARE(input.update(up, 200, false), QStringList{"shelfUp"});
    }

    void theLeftButtonPicksUpTheBox()
    {
        InputInterpreter input;
        InputFrame west;
        west.west = true;
        QCOMPARE(input.update(west, 0, false), QStringList{"pickUp"});
        QVERIFY(input.update(west, 100, false).isEmpty());
    }

    void leavingAGameTakesAHeldCombo()
    {
        InputInterpreter input;
        InputFrame combo;
        combo.select = true;
        combo.start = true;
        QVERIFY(input.update(combo, 0, true).isEmpty());
        // A tap is left to the game, which may use it for itself.
        QVERIFY(input.update(InputFrame{}, 300, true).isEmpty());
        QVERIFY(input.update(combo, 400, true).isEmpty());
        QVERIFY(input.update(combo, 1200, true).isEmpty());
        QCOMPARE(input.update(combo, 1400, true), QStringList{"exitGame"});
        QVERIFY(input.update(combo, 1500, true).isEmpty());
    }

    void gameButtonsNeverReachTheDrawer()
    {
        InputInterpreter input;
        InputFrame play;
        play.south = true;
        play.right = true;
        QVERIFY(input.update(play, 0, true).isEmpty());
        // Still held as the game ends: this must not start another game.
        QVERIFY(input.update(play, 100, false).isEmpty());
        QVERIFY(input.update(play, 200, false).isEmpty());
    }

    void eightBitDoPadsConfirmOnTheRight()
    {
        QVERIFY(Gamepad::usesNintendoLayout("8BitDo Pro 2"));
        QVERIFY(Gamepad::usesNintendoLayout("8bitdo SN30 Pro"));
        QVERIFY(!Gamepad::usesNintendoLayout("Xbox One Wireless Controller"));
        QVERIFY(!Gamepad::usesNintendoLayout(""));
    }

    void coverSearchFindsWhatTheFileMeans()
    {
        const QStringList ps1{"Final Fantasy VII (Europe) (Disc 1)", "Final Fantasy VII (Japan) (Disc 1)",
                              "Final Fantasy VII (USA) (Disc 2)", "Final Fantasy VII (USA) (Disc 1)",
                              "Final Fantasy VIII (USA) (Disc 1)", "Final Fantasy VII (USA) (Demo)"};
        QCOMPARE(Artwork::closestBoxart("Final Fantasy VII (T)", ps1), QString("Final Fantasy VII (USA) (Disc 1)"));

        const QStringList snes{"Dragon Quest VI - Maboroshi no Daichi (Japan)", "Dragon Quest V - Tenkuu no Hanayome (Japan)",
                               "Live A Live (Japan)", "Live A Live (Japan) [T-En by Aeon Genesis v2.00 Deluxe]"};
        QCOMPARE(Artwork::closestBoxart("Dragon Quest V", snes), QString("Dragon Quest V - Tenkuu no Hanayome (Japan)"));
        QCOMPARE(Artwork::closestBoxart("Live A Live English v2.00", snes), QString("Live A Live (Japan) [T-En by Aeon Genesis v2.00 Deluxe]"));
        QCOMPARE(Artwork::closestBoxart("Live A Live", snes), QString("Live A Live (Japan)"));
    }

    void coverSearchIgnoresNamingStyle()
    {
        const QStringList catalog{"Final Fantasy VII (USA) (Disc 1)", "Legend of Zelda, The - A Link to the Past (USA)",
                                  "Ratchet & Clank (USA)", "Luigi's Mansion (USA)", "Mega Man X (USA)", "Mega Man 10 (USA)",
                                  "Metal Gear Solid 2 - Sons of Liberty (USA)", "Suikoden (USA)"};
        QCOMPARE(Artwork::closestBoxart("final_fantasy_7", catalog), QString("Final Fantasy VII (USA) (Disc 1)"));
        QCOMPARE(Artwork::closestBoxart("Final.Fantasy.VII", catalog), QString("Final Fantasy VII (USA) (Disc 1)"));
        QCOMPARE(Artwork::closestBoxart("The Legend of Zelda - A Link to the Past", catalog), QString("Legend of Zelda, The - A Link to the Past (USA)"));
        QCOMPARE(Artwork::closestBoxart("Ratchet and Clank", catalog), QString("Ratchet & Clank (USA)"));
        QCOMPARE(Artwork::closestBoxart("Luigis Mansion", catalog), QString("Luigi's Mansion (USA)"));
        QCOMPARE(Artwork::closestBoxart("Mega Man X", catalog), QString("Mega Man X (USA)"));
        QCOMPARE(Artwork::closestBoxart("Metal Gear Solid II", catalog), QString("Metal Gear Solid 2 - Sons of Liberty (USA)"));
        QCOMPARE(Artwork::closestBoxart("Suikoden - Special Edition", catalog), QString("Suikoden (USA)"));
    }

    void coverSearchWouldRatherFindNothingThanTheWrongGame()
    {
        const QStringList catalog{"Dragon Quest VI (Japan)", "Final Fantasy VIII (USA)", "Super Mario RPG Deluxe (USA)"};
        QCOMPARE(Artwork::closestBoxart("Dragon Quest V", catalog), QString());
        QCOMPARE(Artwork::closestBoxart("Final Fantasy VII (USA)", catalog), QString());
        QCOMPARE(Artwork::closestBoxart("Super Mario RPG", catalog), QString());
        QCOMPARE(Artwork::closestBoxart("", catalog), QString());
    }

    void theServersListIsRead()
    {
        const QByteArray page = "<a href=\"?C=N;O=D\">Name</a><a href=\"/parent/\">Up</a>"
                                "<a href=\"Final%20Fantasy%20VII%20(USA)%20(Disc%201).png\">x</a>"
                                "<a href=\"'99%20Koushien%20(Japan).png\">y</a>";
        QCOMPARE(Artwork::parseCatalog(page), (QStringList{"Final Fantasy VII (USA) (Disc 1)", "'99 Koushien (Japan)"}));
    }

    void gitHubRepoNames()
    {
        const QHash<QString, QString> repos{
            {"nes", "Nintendo_-_Nintendo_Entertainment_System"}, {"snes", "Nintendo_-_Super_Nintendo_Entertainment_System"},
            {"n64", "Nintendo_-_Nintendo_64"},                   {"gc", "Nintendo_-_GameCube"},
            {"wii", "Nintendo_-_Wii"},                           {"gb", "Nintendo_-_Game_Boy"},
            {"gbc", "Nintendo_-_Game_Boy_Color"},                {"gba", "Nintendo_-_Game_Boy_Advance"},
            {"nds", "Nintendo_-_Nintendo_DS"},                   {"ps1", "Sony_-_PlayStation"},
            {"genesis", "Sega_-_Mega_Drive_-_Genesis"},          {"dreamcast", "Sega_-_Dreamcast"},
            {"ps2", "Sony_-_PlayStation_2"},                     {"psp", "Sony_-_PlayStation_Portable"}};
        QCOMPARE(repos.size(), Library::systems().size());
        for (const auto &system : Library::systems())
            QCOMPARE(Library::thumbnailRepo(system.id), repos.value(system.id));
    }

    void gitHubTreeIsRead()
    {
        const QByteArray root = R"({"tree":[{"path":"Named_Boxarts","type":"tree","sha":"abc"},
                                            {"path":"Named_Snaps","type":"tree","sha":"def"},
                                            {"path":"README.md","type":"blob","sha":"123"}],"truncated":false})";
        QCOMPARE(Artwork::gitHubTreeId(root, "Named_Boxarts"), QString("abc"));
        QCOMPARE(Artwork::gitHubTreeId(root, "Named_Titles"), QString());
        const QByteArray folder = R"({"tree":[{"path":"Chrono Trigger (USA).png","type":"blob"},
                                              {"path":"notes.txt","type":"blob"},
                                              {"path":"Sub","type":"tree"}]})";
        QCOMPARE(Artwork::parseGitHubTree(folder), QStringList{"Chrono Trigger (USA)"});
        QVERIFY(Artwork::parseGitHubTree("not json").isEmpty());
    }

    void missOnlyWhenAListSaysSo()
    {
        using O = Artwork::Outcome;
        using S = Artwork::Step;
        QCOMPARE(Artwork::nextStep(O::Picture, true, true, false), S::Done);
        QCOMPARE(Artwork::nextStep(O::NotThere, true, true, false), S::NextName);
        // GitHub had none of the names, or didn't answer: the other server next.
        QCOMPARE(Artwork::nextStep(O::NotThere, false, true, false), S::NextSource);
        QCOMPARE(Artwork::nextStep(O::NoAnswer, true, true, false), S::NextSource);
        // Nobody had it by name: the list decides.
        QCOMPARE(Artwork::nextStep(O::NotThere, false, false, false), S::Search);
        QCOMPARE(Artwork::nextStep(O::NoAnswer, true, false, false), S::Search);
        // The list's own pick wasn't there either: that's for later, not "missing".
        QCOMPARE(Artwork::nextStep(O::NotThere, false, false, true), S::Later);
    }

    void artComesFromGitHubWhenTheServerIsDown()
    {
        QTemporaryDir root;
        const QString repo = Library::thumbnailRepo("snes");
        QDir(root.path()).mkpath("files/" + repo + "/master/Named_Boxarts");
        QDir(root.path()).mkpath("api/" + repo + "/git/trees");
        QDir(root.path()).mkpath("cache/art/snes");
        QDir(root.path()).mkpath("cache/catalogs");
        QImage picture(4, 6, QImage::Format_RGB32);
        picture.fill(Qt::red);
        QVERIFY(picture.save(root.filePath("files/" + repo + "/master/Named_Boxarts/Chrono Trigger (USA).png")));
        write(root.filePath("api/" + repo + "/git/trees/master"),
              R"({"tree":[{"path":"Named_Boxarts","type":"tree","sha":"boxes"}]})");
        write(root.filePath("api/" + repo + "/git/trees/boxes"),
              R"({"tree":[{"path":"Chrono Trigger (USA).png","type":"blob"}],"truncated":false})");

        // A week-old list without the game, and a game marked missing because of it.
        const QString catalog = root.filePath("cache/catalogs/snes.txt");
        write(catalog, "Something Else (USA)\n");
        QFile old(catalog);
        QVERIFY(old.open(QIODevice::ReadWrite));
        QVERIFY(old.setFileTime(QDateTime::currentDateTime().addDays(-8), QFileDevice::FileModificationTime));
        old.close();

        ArtSources sources;
        sources.gitHubFiles = QUrl::fromLocalFile(root.filePath("files")).toString();
        sources.gitHubApi = QUrl::fromLocalFile(root.filePath("api")).toString();
        // libretro's server, down.
        sources.libretro = QUrl::fromLocalFile(root.filePath("down")).toString();
        Artwork artwork(root.filePath("games"), root.filePath("cache/art"), sources);
        write(root.filePath("cache/art/snes/stale.png.none"), "");

        QSignalSpy ready(&artwork, &Artwork::ready);
        // Hand-named, so it's only found through the list.
        artwork.request("key", "snes", "chrono_trigger");
        QTRY_COMPARE_WITH_TIMEOUT(ready.size(), 1, 5000);
        QCOMPARE(ready.first().at(0).toString(), QString("key"));
        QVERIFY(!artwork.cached("snes", "chrono_trigger").isEmpty());
        // The new list was kept, and what the old one called missing gets another look.
        QVERIFY(QString::fromUtf8(read(catalog)).contains("Chrono Trigger (USA)"));
        QVERIFY(!QFile::exists(root.filePath("cache/art/snes/stale.png.none")));
    }

    void nothingIsMissingWhileEverythingIsDown()
    {
        QTemporaryDir root;
        ArtSources sources;
        sources.gitHubFiles = QUrl::fromLocalFile(root.filePath("down1")).toString();
        sources.gitHubApi = QUrl::fromLocalFile(root.filePath("down2")).toString();
        sources.libretro = QUrl::fromLocalFile(root.filePath("down3")).toString();
        Artwork artwork(root.filePath("games"), root.filePath("cache/art"), sources);
        QSignalSpy ready(&artwork, &Artwork::ready);
        artwork.request("key", "snes", "Chrono Trigger (USA)");
        QTest::qWait(500);
        QCOMPARE(ready.size(), 0);
        QVERIFY(!artwork.knownMissing("snes", "Chrono Trigger (USA)"));
        QVERIFY(QDir(root.filePath("cache/art/snes")).entryList({"*.none"}).isEmpty());
    }

    void searchMatchesWords()
    {
        QVERIFY(Library::matches("zel", "The Legend of Zelda - Ocarina of Time", "N64"));
        QVERIFY(Library::matches("ocarina ZELDA", "The Legend of Zelda - Ocarina of Time", "N64"));
        QVERIFY(Library::matches("final fantasy 7", "Final Fantasy VII", "PS1"));
        QVERIFY(Library::matches("final fantasy vii", "Final Fantasy 7", "PS1"));
        QVERIFY(Library::matches("pokemon", "Pokémon Crystal", "Game Boy Color"));
        QVERIFY(Library::matches("links", "Link's Awakening", "Game Boy"));
        // A console's name finds its games, and narrows others.
        QVERIFY(Library::matches("gba", "Golden Sun", "GBA gba"));
        QVERIFY(Library::matches("snes mario", "Super Mario World", "SNES snes"));
        QVERIFY(!Library::matches("snes mario", "Super Mario 64", "N64 n64"));
        // From the start of a word only, and a lone v isn't 5.
        QVERIFY(!Library::matches("me", "007 - Nightfire", "GameCube gc"));
        QVERIFY(Library::matches("me", "Metroid Prime", "GameCube gc"));
        QVERIFY(Library::matches("v", "Vagrant Story", "PS1"));
        QVERIFY(!Library::matches("qzx", "Vagrant Story", "PS1"));
        QVERIFY(!Library::matches("  ", "Vagrant Story", "PS1"));
    }

    void searchListsMatchesAndLeavesTheShelfAlone()
    {
        QTemporaryDir root;
        QDir(root.path()).mkpath("roms/snes");
        QDir(root.path()).mkpath("roms/gba");
        QDir(root.path()).mkpath("roms/ps1");
        write(root.filePath("roms/snes/Chrono Trigger (USA).sfc"), "x");
        write(root.filePath("roms/snes/Super Metroid (USA).sfc"), "x");
        write(root.filePath("roms/gba/Metroid Fusion (USA).gba"), "x");
        write(root.filePath("roms/gba/Golden Sun (USA).gba"), "x");
        write(root.filePath("roms/ps1/Final Fantasy VII (USA).chd"), "x");
        Library library(root.path(), root.filePath("state.ini"));
        library.setShelf("gba");
        const int onShelf = library.rowCount();
        QCOMPARE(onShelf, 2);

        QSignalSpy changed(&library, &Library::searchChanged);
        library.setSearching(true);
        QCOMPARE(library.rowCount(), 0);
        QVERIFY(library.searchConsoles().isEmpty());

        library.setSearch("metroid");
        QCOMPARE(library.rowCount(), 2);
        QCOMPARE(library.gameAt(0).value("title").toString(), QString("Metroid Fusion"));
        QCOMPARE(library.gameAt(1).value("title").toString(), QString("Super Metroid"));

        // Another letter that keeps both: nothing is taken away or put back,
        // so the boxes on the shelf don't arrive a second time.
        QSignalSpy reset(&library, &QAbstractItemModel::modelReset);
        QSignalSpy removed(&library, &QAbstractItemModel::rowsRemoved);
        QSignalSpy inserted(&library, &QAbstractItemModel::rowsInserted);
        library.setSearch("metr");
        library.setSearch("metro");
        QCOMPARE(library.rowCount(), 2);
        QCOMPARE(reset.size() + removed.size() + inserted.size(), 0);
        // Narrowing takes away only what stopped matching.
        library.setSearch("metroid f");
        QCOMPARE(library.rowCount(), 1);
        QCOMPARE(removed.size(), 1);
        QCOMPARE(library.gameAt(0).value("title").toString(), QString("Metroid Fusion"));
        // And widening puts back only what's new, in its place.
        library.setSearch("metroid");
        QCOMPARE(inserted.size(), 1);
        QCOMPARE(library.gameAt(1).value("title").toString(), QString("Super Metroid"));
        QCOMPARE(reset.size(), 0);

        library.setSearch("final fantasy 7");
        QCOMPARE(library.rowCount(), 1);
        QCOMPARE(library.gameAt(0).value("system").toString(), QString("ps1"));

        // A console by name: its games, and the console itself as a way in.
        library.setSearch("gba");
        QCOMPARE(library.rowCount(), 2);
        QCOMPARE(library.searchConsoles().size(), 1);
        QCOMPARE(library.searchConsoles().first().toMap().value("id").toString(), QString("gba"));
        // Consoles with no games have no shelf to go to.
        library.setSearch("wii");
        QCOMPARE(library.rowCount(), 0);
        QVERIFY(library.searchConsoles().isEmpty());

        library.setSearch("qzx");
        QCOMPARE(library.rowCount(), 0);
        QVERIFY(changed.size() >= 5);

        library.setSearching(false);
        QCOMPARE(library.shelf(), QString("gba"));
        QCOMPARE(library.rowCount(), onShelf);
        QCOMPARE(library.search(), QString());
    }

    void selectOpensSearch()
    {
        InputInterpreter input;
        InputFrame frame;
        input.update(frame, 0, false);
        frame.select = true;
        QCOMPARE(input.update(frame, 16, false), QStringList{"search"});
        // Held, it's one press.
        QVERIFY(input.update(frame, 32, false).isEmpty());
        frame.select = false;
        input.update(frame, 48, false);
        // In a game Select is the game's.
        frame.select = true;
        QVERIFY(input.update(frame, 64, true).isEmpty());
    }

    void stickLeansFromItsEdge()
    {
        QCOMPARE(Gamepad::leanFrom(0, 0), QPointF());
        QCOMPARE(Gamepad::leanFrom(5000, -3000), QPointF());
        QCOMPARE(Gamepad::leanFrom(32767, 0), QPointF(1, 0));
        const QPointF half = Gamepad::leanFrom(-19000, 0);
        QVERIFY(half.x() < -0.3 && half.x() > -0.7);
        const QPointF corner = Gamepad::leanFrom(32767, 32767);
        QVERIFY(std::hypot(corner.x(), corner.y()) < 1.001);
    }

    // However it's pulled, whatever the box and however the frames fall, the wrap
    // comes off, never goes back on, and stays in one place in the world.
    void wrapAlwaysComesOff_data()
    {
        QTest::addColumn<bool>("cardboard");
        QTest::addColumn<double>("aspect");
        QTest::addColumn<QString>("how");
        for (const bool cardboard : {true, false})
            for (const double aspect : {0.58, 1.0, 1.4})
                for (const char *how : {"alone", "left", "right", "up", "down", "wild", "gentle", "mouse"})
                    QTest::addRow("%s %.2f %s", cardboard ? "cardboard" : "case", aspect, how) << cardboard << aspect << how;
    }
    void wrapAlwaysComesOff()
    {
        QFETCH(bool, cardboard);
        QFETCH(double, aspect);
        QFETCH(QString, how);
        FilmSheet film;
        film.reset(cardboard ? FilmSheet::Shrink : FilmSheet::Case, float(aspect), 0.12f, 42);
        std::mt19937 random(7);
        std::uniform_real_distribution<float> any(-1, 1);
        float seconds = 0, was = 0;
        int frames = 0;
        while (!film.gone() && seconds < 20) {
            if (how == "alone") film.finish();
            else if (how == "left") film.pull(-1, 0);
            else if (how == "right") film.pull(1, 0);
            else if (how == "up") film.pull(0, 1);
            else if (how == "down") film.pull(0, -1);
            else if (how == "wild") film.pull(any(random), any(random));
            else if (how == "gentle") film.pull(-0.3f, -0.1f);
            else film.drag(-std::min(1.6f, seconds * 1.5f), -std::min(0.4f, seconds * 0.4f));
            const float frame = how == "wild" ? 0.03f + 0.03f * any(random) : 1.0f / 60;
            film.advance(frame);
            seconds += frame;
            QVERIFY(film.progress() >= was);
            was = film.progress();
            if (++frames % 12)
                continue;
            for (const auto &node : film.nodes()) {
                QVERIFY(std::isfinite(node.at.x()) && std::isfinite(node.at.y()) && std::isfinite(node.at.z()));
                QVERIFY(node.at.length() < 25);
            }
        }
        QVERIFY(film.gone());
        QCOMPARE(film.progress(), 1.0f);
        if (how == "alone")
            QVERIFY2(seconds > 2.0f && seconds < 3.1f, qPrintable(QString::number(seconds)));
    }
    void wrapWaitsForYou()
    {
        FilmSheet film, twin;
        for (FilmSheet *each : {&film, &twin})
            each->reset(FilmSheet::Shrink, 1.36f, 0.17f, 5);
        for (int i = 0; i < 60 * 30; ++i)
            film.advance(1.0f / 60);
        QVERIFY(film.progress() < 0.1f);
        // The same game always tears the same way.
        film = twin;
        for (int i = 0; i < 90; ++i) {
            film.finish(); twin.finish();
            film.advance(1.0f / 60); twin.advance(1.0f / 60);
        }
        QCOMPARE(film.nodes().front().at, twin.nodes().front().at);
        QCOMPARE(film.progress(), twin.progress());
    }

    void wavIsRead()
    {
        QFile shipped(QStringLiteral(NOOK_SOURCE) + "/sounds/move.wav");
        QVERIFY(shipped.open(QIODevice::ReadOnly));
        int rate = 0;
        const QList<qint16> samples = Sounds::readWav(shipped.readAll(), &rate);
        QCOMPARE(rate, 44100);
        QVERIFY(samples.size() > 10000);
        QVERIFY(Sounds::readWav("RIFFxxxxWAVE").isEmpty());
        QVERIFY(Sounds::readWav("not a wav at all").isEmpty());
    }

    void soundsMixAndRingOut()
    {
        const QList<qint16> one{100, 200, 300, 400};
        const QList<qint16> loud{30000, 30000};
        SoundMixer mixer;
        QVERIFY(!mixer.ringing());
        mixer.add(&one);
        qint16 out[3] = {7, 7, 7};
        mixer.mix(out, 3);
        QCOMPARE(out[0], qint16(100));
        QCOMPARE(out[2], qint16(300));
        QVERIFY(mixer.ringing());
        // A second sound on top of the first one's last sample, then silence.
        mixer.add(&one);
        mixer.mix(out, 3);
        QCOMPARE(out[0], qint16(500));
        QCOMPARE(out[1], qint16(200));
        mixer.mix(out, 3);
        QCOMPARE(out[0], qint16(400));
        QCOMPARE(out[1], qint16(0));
        QVERIFY(!mixer.ringing());
        // Loud on loud stops at the top rather than wrapping round.
        mixer.add(&loud);
        mixer.add(&loud);
        mixer.mix(out, 3);
        QCOMPARE(out[0], qint16(32767));
        // Only so many at once.
        for (int i = 0; i < 20; ++i)
            mixer.add(&one);
        mixer.mix(out, 1);
        QCOMPARE(out[0], qint16(100 * SoundMixer::MaxVoices));
    }

    void soundsComeUpAndFadeAway()
    {
        const QList<qint16> steady(100, qint16(1000));
        SoundMixer mixer;
        mixer.add(&steady, true, 10);
        qint16 out[20];
        mixer.mix(out, 20);
        QCOMPARE(out[0], qint16(0));
        QCOMPARE(out[5], qint16(500));
        QCOMPARE(out[10], qint16(1000));
        QCOMPARE(out[19], qint16(1000));
        // Round and round, for as long as it's wanted.
        for (int i = 0; i < 50; ++i)
            mixer.mix(out, 20);
        QCOMPARE(out[7], qint16(1000));
        mixer.release(&steady, 10);
        mixer.mix(out, 20);
        QCOMPARE(out[0], qint16(1000));
        QCOMPARE(out[5], qint16(500));
        QCOMPARE(out[15], qint16(0));
        QVERIFY(!mixer.ringing());
    }

    void roomSoundsGoRound()
    {
        QTemporaryDir dir;
        const QString settings = dir.path() + "/settings.ini";
        Preferences room(dir.path(), settings);
        QCOMPARE(room.roomSound(), QString("quiet"));
        room.setRoomSound(room.nextRoomSound());
        QCOMPARE(room.roomSound(), QString("rain"));
        // There's no music to play, so it's left out.
        QCOMPARE(room.nextRoomSound(), QString("quiet"));
        QDir(dir.path()).mkpath("music");
        write(dir.path() + "/music/song.ogg", "not really");
        QCOMPARE(room.nextRoomSound(), QString("music"));
        room.setRoomSound("music");
        QCOMPARE(room.nextRoomSound(), QString("quiet"));
        QCOMPARE(Preferences(dir.path(), settings).roomSound(), QString("music"));
        // The file's gone again, and so is the music.
        QFile::remove(dir.path() + "/music/song.ogg");
        QCOMPARE(Preferences(dir.path(), settings).roomSound(), QString("quiet"));
        // There was a fire to choose once. Anyone who had it on gets quiet.
        room.setRoomSound("fire");
        QCOMPARE(Preferences(dir.path(), settings).roomSound(), QString("quiet"));
    }

    void musicFromBeforeIsKept()
    {
        QTemporaryDir dir;
        QDir(dir.path()).mkpath("music");
        write(dir.path() + "/music/song.ogg", "not really");
        write(dir.path() + "/settings.ini", "[music]\nenabled=true\n");
        QCOMPARE(Preferences(dir.path(), dir.path() + "/settings.ini").roomSound(), QString("music"));
    }

    void lampIsRemembered()
    {
        QTemporaryDir dir;
        const QString settings = dir.path() + "/settings.ini";
        Preferences room(dir.path(), settings);
        QVERIFY(room.lampOn());
        QSignalSpy switched(&room, &Preferences::lampChanged);
        room.setLampOn(false);
        room.setLampOn(false);
        QCOMPARE(switched.size(), 1);
        QVERIFY(!Preferences(dir.path(), settings).lampOn());
    }

    void hintsStayAsYouLeftThem()
    {
        QTemporaryDir dir;
        const QString settings = dir.path() + "/settings.ini";
        Preferences room(dir.path(), settings);
        QVERIFY(room.hintsShown());
        QSignalSpy changed(&room, &Preferences::hintsChanged);
        room.setHintsShown(false);
        room.setHintsShown(false);
        QCOMPARE(changed.size(), 1);
        QVERIFY(!Preferences(dir.path(), settings).hintsShown());
        room.setHintsShown(true);
        QVERIFY(Preferences(dir.path(), settings).hintsShown());
    }

    void stickSwitchesTheLamp()
    {
        InputInterpreter input;
        InputFrame frame;
        input.update(frame, 0, false);
        frame.stick = true;
        QCOMPARE(input.update(frame, 16, false), QStringList{"lamp"});
        QVERIFY(input.update(frame, 32, false).isEmpty());
        frame.stick = false;
        input.update(frame, 48, false);
        // In a game it's the game's.
        frame.stick = true;
        QVERIFY(input.update(frame, 64, true).isEmpty());
    }

    void themeFallsBack()
    {
        QTemporaryDir dir;
        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QString("#FFD60A"));
        QCOMPARE(theme.accentForeground(), QString("black"));
        QVERIFY(theme.dark());
    }

    void themeReadsThePalette()
    {
        QTemporaryDir dir;
        QDir(dir.path()).mkpath("theme");
        write(dir.path() + "/theme/colors.toml",
              "mode = \"light\"\naccent = \"#112233\"\nbackground = \"#ffffff\"\ndark_background = \"#f5f5f5\"\n"
              "foreground = \"#000000\"\ndark_foreground = \"#c0c0c0\"\nmuted = \"#808080\"\n");
        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QString("#112233"));
        QCOMPARE(theme.background(), QString("#ffffff"));
        QCOMPARE(theme.surface(), QString("#f5f5f5"));
        QCOMPARE(theme.foreground(), QString("#000000"));
        QCOMPARE(theme.muted(), QString("#808080"));
        QVERIFY(!theme.dark());
    }

    void everyThemeHasABookcase()
    {
        const auto luminance = [](const QVariant &colour) {
            const auto c = colour.value<QVector4D>();
            return .2126 * c.x() + .7152 * c.y() + .0722 * c.z();
        };
        // One made for it.
        const auto made = Theme::finishFor("gruvbox", "#282828", true);
        QCOMPARE(made["picture"].toString(), QString("gruvbox"));
        QCOMPARE(made["room"].toInt(), 2);
        QVERIFY(made["light"].toMap()["night"].toMap().contains("lamp"));
        // Any other is painted its own background, within reason, in some finish that exists.
        for (const char *background : {"#000000", "#ffffff", "#ff0000", "#0000ff", "#1a1b26", "#fbf1c7", "#808080"})
            for (const bool dark : {true, false}) {
                const auto finish = Theme::finishFor("somebody's own", background, dark);
                QCOMPARE(finish["room"].toInt(), dark ? 1 : 0);
                QVERIFY(QFile::exists(NOOK_SOURCE "/room/" + finish["picture"].toString() + "-lamp.webp") || !QFile::exists(NOOK_SOURCE "/room/white-lamp.webp"));
                const double wall = luminance(finish["wall"]);
                QVERIFY2(dark ? wall > .008 && wall < .2 : wall > .15 && wall < .85, background);
            }
    }

    void translatorFallsBackToEnglish()
    {
        QTemporaryDir dir;
        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.language(), QString("en"));
        QVERIFY(translator.translate("Main", "Play").isNull());
    }

private:
    static void write(const QString &path, const QByteArray &contents)
    {
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write(contents);
    }

    static QByteArray read(const QString &path)
    {
        QFile file(path);
        return file.open(QIODevice::ReadOnly) ? file.readAll() : QByteArray();
    }
};

QTEST_MAIN(NookTests)
#include "nook_tests.moc"
