#pragma once

#include <QColor>
#include <QAbstractListModel>
#include <QFileSystemWatcher>
#include <QSettings>
#include <QTimer>
#include <QVariantList>
#include <memory>

class Artwork;

// How a game for a system looks on the shelf: the kind of box it came in.
struct SystemLook {
    // cart-box, jewel, keep, small-box, ds-case or umd-case.
    QString form;
    // Width over height of the drawn cover.
    double coverAspect = 0.72;
    // How thick the box is, against its width.
    double thickness = 0.1;
    // Cardboard takes the light softly; plastic shines.
    double gloss = 0.11;
    // Disc against the box's width, for the sleeve. 0 for cartridges.
    double discSize = 0;
    // black, silver or umd.
    QString disc;
};

struct SystemInfo {
    QString id;
    QString label;
    QString family;
    QStringList extensions;
    // The folder name libretro's thumbnail server files this system's art under.
    QString thumbnailSystem;
    // The RetroArch core that plays it. Empty when it runs on its own emulator.
    QString core;
    // Disc systems get "(Disc N)" files grouped into one game.
    bool discBased = false;
    // How a chosen disc boots: a playlist with it first, or the disc file itself.
    bool bootsDiscFile = false;
    SystemLook look;
};

struct FamilyInfo {
    QString id;
    QString label;
};

struct Game {
    QString path;
    QString baseName;
    QString title;
    QString system;
    QString art;
    qint64 lastPlayed = 0;
    int playCount = 0;
    // Time spent in it, in seconds.
    qint64 playSeconds = 0;
    bool favourite = false;
    // Never opened, so still in its wrap. A minute in RetroArch before Nook
    // came along counts as opened; a quick test of a core doesn't.
    bool sealed() const { return playCount == 0 && playSeconds < 60; }
    // Every disc in order, for a game on more than one. Empty otherwise.
    QStringList discs;
    // How many discs it came on, however they're stored.
    int discCount = 1;
};

// Every game in ~/Games/roms, read-only. Picks up new files on its own, so
// dropping a game in the folder is all it takes to add it to the drawer.
class Library : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ rowCountProperty NOTIFY listChanged)
    Q_PROPERTY(int total READ total NOTIFY listChanged)
    // The shelf you're on: "recent", "favourites", or a system's id. Empty only with no games.
    Q_PROPERTY(QString shelf READ shelf WRITE setShelf NOTIFY shelfChanged)
    // The bookcase, top to bottom: Recently played if anything has been, then
    // Favourites if there are any, then each system with games, in the systems table's order.
    Q_PROPERTY(QVariantList shelves READ shelves NOTIFY listChanged)
    Q_PROPERTY(QString shelfLabel READ shelfLabel NOTIFY listChanged)
    Q_PROPERTY(QString romsPath READ romsPath CONSTANT)
    // Searching: the list is every game that matches, from every shelf, and the
    // shelf you were on is left as it was for when you stop.
    Q_PROPERTY(bool searching READ searching WRITE setSearching NOTIFY searchChanged)
    Q_PROPERTY(QString search READ search WRITE setSearch NOTIFY searchChanged)
    // The consoles whose own name matches, as shortcuts to their shelves.
    Q_PROPERTY(QVariantList searchConsoles READ searchConsoles NOTIFY searchChanged)

public:
    enum Role { TitleRole = Qt::UserRole + 1, SystemRole, SystemLabelRole, PathRole, ArtRole, LastPlayedRole, HueRole, DiscsRole,
                SealedRole, FavouriteRole };

    explicit Library(const QString &gamesRoot, const QString &statePath, Artwork *artwork = nullptr,
                     QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    int rowCountProperty() const { return m_visible.size(); }
    int total() const { return m_all.size(); }
    QString shelf() const { return m_shelf; }
    void setShelf(const QString &shelf);
    QVariantList shelves() const;
    QString shelfLabel() const;
    // The shelves' ids, top to bottom.
    QStringList shelfOrder() const;
    QString romsPath() const { return m_gamesRoot + "/roms"; }
    bool searching() const { return m_searching; }
    void setSearching(bool searching);
    QString search() const { return m_search; }
    void setSearch(const QString &search);
    QVariantList searchConsoles() const;
    const QList<Game> &all() const { return m_all; }

    Q_INVOKABLE void rescan();
    Q_INVOKABLE int indexOfPath(const QString &path) const;
    Q_INVOKABLE QVariantMap gameAt(int row) const;
    // With a disc, also remembers that as the one this game was left on.
    Q_INVOKABLE void markPlayed(const QString &path, int disc = -1);
    Q_INVOKABLE void addPlayTime(const QString &path, qint64 seconds);
    // Returns whether it's a favourite now.
    Q_INVOKABLE bool toggleFavourite(const QString &path);
    // Games Nook has no time for yet start from what RetroArch noted itself.
    // Only ever read, and only once for each game.
    void takeRuntimeLogs(const QString &folder);
    // What to hand the emulator to boot a disc (-1: the one it was left on).
    // RetroArch takes a playlist in a fixed order and is told the disc separately,
    // Dolphin boots whatever a playlist lists first, and ARMSX2 only takes one
    // disc. Playlists Nook writes live in its state folder, not with the games.
    Q_INVOKABLE QString launchPathFor(const QString &path, int disc = -1) const;
    // Up and down the bookcase, round and round: after the last shelf comes the first.
    // Nothing when there's only the one, so it can nudge instead.
    Q_INVOKABLE QString shelfAfter(int delta) const;
    // The shoulders: the first shelf of the family above or below.
    Q_INVOKABLE QString familyShelfAfter(int delta) const;
    // Both of those, taken. False where there was nowhere to go.
    Q_INVOKABLE bool stepShelf(int delta);
    Q_INVOKABLE bool stepFamily(int delta);
    // A few of a shelf's games, for the shelves peeking in above and below.
    Q_INVOKABLE QVariantList peek(const QString &shelf, int limit) const;
    // A shelf as you'd find it on the way there: the game you left it on (or its first), with
    // those standing either side, as {games, at, count}.
    Q_INVOKABLE QVariantMap glimpse(const QString &shelf, const QString &path, int beside) const;
    // The look of a system's boxes, for QML.
    Q_INVOKABLE QVariantMap look(const QString &system) const;
    // A console's picture. kind is "" for the shelf, "small" for the rail, or
    // "open" as it stands waiting for a game.
    Q_INVOKABLE QString consoleArt(const QString &system, const QString &kind = {}) const;
    // The colour a cover has along its left edge, for the side of its box.
    Q_INVOKABLE QColor edgeColour(const QString &art) const;
    // The colours a cover would lend the side of its box: paper is what most of it
    // is, ink reads on that, and accent is the strongest colour that stands out on
    // the paper, or on ground if that's given. The console's own strip doesn't count.
    Q_INVOKABLE QVariantMap printed(const QString &art, const QString &system, const QColor &ground = {}) const;
    // A title as a box's side has it: the name, then what follows it, if anything.
    Q_INVOKABLE static QStringList printedTitle(const QString &title);
    // Every system in a family (all of them, games or not), for the empty drawer.
    Q_INVOKABLE QVariantList lineup(const QString &family) const;
    // The family a shelf belongs to. Recently played is a family of its own.
    Q_INVOKABLE QString familyOf(const QString &shelf) const;

    static constexpr int RecentLimit = 10;

    static const QList<SystemInfo> &systems();
    static const QList<FamilyInfo> &families();
    // What a RetroArch core calls itself, which names its folders too.
    static QString coreName(const QString &core);
    // Seconds played, from one of RetroArch's runtime logs. 0 if it can't be read.
    static qint64 runtimeInLog(const QByteArray &log);
    static const SystemInfo *systemById(const QString &id);
    static QString cleanTitle(const QString &baseName);
    // A title with its naming style gone, so "final_fantasy_7" and "Final
    // Fantasy VII" compare equal, and so do "The Legend of Zelda" and "Legend
    // of Zelda, The".
    static QString comparable(QString title);
    // Whether every word typed starts a word of the title or the console's name.
    // The start of a word is enough ("zel"), accents don't count, and 7 finds VII.
    static bool matches(const QString &query, const QString &title, const QString &console);
    // Drops what a fan patch adds to a file's name: "Game English v2.00" is "Game".
    static QString withoutPatchName(QString name);
    static QStringList thumbnailCandidates(const QString &baseName);
    // The name of libretro's GitHub copy of a system's thumbnails.
    static QString thumbnailRepo(const QString &system);
    // The playable files in a folder: a .cue hides the tracks it lists, and an
    // .m3u hides the discs it lists, so one game shows up once.
    static QStringList scanFolder(const QString &directory, const QStringList &extensions);
    // Sorts files into games: "Saga (Disc 1)" and "Saga (Disc 2)" in one folder
    // become one list, in disc order. Anything else is a list of one.
    static QList<QStringList> groupDiscs(const QStringList &files);

signals:
    void listChanged();
    void shelfChanged();
    void searchChanged();
    // A cover arrived, so the shelves peeking in can redraw.
    void artChanged();

private:
    void rebuildVisible();
    // Moves to the nearest shelf still standing if this one is gone.
    bool settleShelf();
    QList<int> searchMatches() const;
    void armWatcher();
    int countFor(const QString &shelf) const;
    QList<int> gamesOn(const QString &shelf) const;
    // Where a shelf stands in the bookcase, games or not.
    static int placeOf(const QString &shelf);
    void applyArt(const QString &path, const QString &art);
    int hueFor(const QString &title) const;
    int lastDisc(const Game &game) const;

    QString m_gamesRoot;
    QString m_stateDirectory;
    QString m_shelf;
    bool m_searching = false;
    QString m_search;
    QList<Game> m_all;
    QList<int> m_visible;
    Artwork *m_artwork;
    std::unique_ptr<QSettings> m_state;
    QFileSystemWatcher m_watcher;
    QTimer m_debounce;
};
