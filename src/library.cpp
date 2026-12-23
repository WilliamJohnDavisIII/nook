#include "library.h"

#include "artwork.h"

#include <QImage>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMap>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSet>
#include <QTextStream>
#include <algorithm>
#include <cmath>

namespace {
QString stateKey(const QString &path) {
    return "played/" + QString::fromLatin1(QCryptographicHash::hash(path.toUtf8(), QCryptographicHash::Sha1).toHex());
}

QString discKey(const QString &path) {
    return "disc/" + QString::fromLatin1(QCryptographicHash::hash(path.toUtf8(), QCryptographicHash::Sha1).toHex());
}

QString timeKey(const QString &path) {
    return "time/" + QString::fromLatin1(QCryptographicHash::hash(path.toUtf8(), QCryptographicHash::Sha1).toHex());
}

QString favouriteKey(const QString &path) {
    return "favourite/" + QString::fromLatin1(QCryptographicHash::hash(path.toUtf8(), QCryptographicHash::Sha1).toHex());
}

// Files a playlist or cue sheet refers to, resolved beside the file itself.
QStringList referencedFiles(const QString &path) {
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text) || file.size() > 256 * 1024)
        return {};
    const QDir directory = QFileInfo(path).absoluteDir();
    const bool cue = path.endsWith(".cue", Qt::CaseInsensitive);
    static const QRegularExpression cueFile(R"re(^\s*FILE\s+"?(.+?)"?\s+\w+\s*$)re",
                                            QRegularExpression::CaseInsensitiveOption);
    QStringList found;
    QTextStream stream(&file);
    while (!stream.atEnd()) {
        const QString line = stream.readLine().trimmed();
        if (line.isEmpty() || line.startsWith('#'))
            continue;
        if (cue) {
            const auto match = cueFile.match(line);
            if (match.hasMatch())
                found << QFileInfo(directory.absoluteFilePath(match.captured(1))).absoluteFilePath();
        } else {
            found << QFileInfo(directory.absoluteFilePath(line)).absoluteFilePath();
        }
    }
    return found;
}

const QRegularExpression &discTag();

// The folder a disc's set lives in. Discs often come each in a folder of their
// own, named after the disc, so that one doesn't count.
QString setFolder(const QFileInfo &disc) {
    const QFileInfo folder(disc.absolutePath());
    return folder.fileName().contains(discTag()) ? folder.absolutePath() : disc.absolutePath();
}

const QRegularExpression &discTag() {
    static const QRegularExpression tag(R"(\s*\((?:Disc|Disk)\s*([0-9]+)[^\)]*\))", QRegularExpression::CaseInsensitiveOption);
    return tag;
}
}

const QList<SystemInfo> &Library::systems() {
    // Looks: form, cover aspect, thickness, gloss, disc size, disc.
    const SystemLook cartridgeBox{"cart-box", 1.36, 0.17, 0.05, 0, {}};
    const SystemLook handheldBox{"small-box", 0.8, 0.175, 0.05, 0, {}};
    static const QList<SystemInfo> list{
        {"nes", "NES", "nintendo", {"nes", "fds", "unf", "unif", "zip", "7z"},
         "Nintendo - Nintendo Entertainment System", "mesen", false, false,
         {"cart-box", 0.72, 0.2, 0.05, 0, {}}},
        {"snes", "SNES", "nintendo", {"sfc", "smc", "swc", "fig", "bs", "st", "zip", "7z"},
         "Nintendo - Super Nintendo Entertainment System", "snes9x", false, false, cartridgeBox},
        {"n64", "N64", "nintendo", {"z64", "n64", "v64", "zip", "7z"}, "Nintendo - Nintendo 64", "parallel_n64",
         false, false, cartridgeBox},
        {"gc", "GameCube", "nintendo", {"rvz", "gcz", "gcm", "iso", "ciso", "wia", "tgc", "m3u"}, "Nintendo - GameCube",
         "dolphin", true, false, {"gc-keep", 0.72, 0.1, 0.11, 0.68, "silver"}},
        // Only standalone Dolphin: RetroArch's core can't start on some machines,
        // and there's no other way in for Wii games.
        {"wii", "Wii", "nintendo", {"rvz", "wbfs", "iso", "wia", "gcz", "ciso", "wad", "m3u"}, "Nintendo - Wii", {},
         true, false, {"white-keep", 0.72, 0.1, 0.11, 0.88, "silver"}},
        {"gb", "Game Boy", "handheld", {"gb", "zip", "7z"}, "Nintendo - Game Boy", "gambatte", false, false,
         handheldBox},
        {"gbc", "Game Boy Color", "handheld", {"gbc", "zip", "7z"}, "Nintendo - Game Boy Color", "gambatte", false,
         false, handheldBox},
        {"gba", "GBA", "handheld", {"gba", "zip", "7z"}, "Nintendo - Game Boy Advance", "mgba", false, false,
         handheldBox},
        {"nds", "DS", "handheld", {"nds", "zip", "7z"}, "Nintendo - Nintendo DS", "melonds", false, false,
         {"ds-case", 0.88, 0.12, 0.11, 0, {}}},
        // The box is a deep plastic clamshell. "bin" is a common name for a dump.
        {"genesis", "Genesis", "sega", {"md", "gen", "smd", "68k", "bin", "zip", "7z"}, "Sega - Mega Drive - Genesis",
         "genesis_plus_gx", false, false, {"keep", 0.71, 0.19, 0.11, 0, {}}},
        // No zip: Flycast takes those for arcade games.
        {"dreamcast", "Dreamcast", "sega", {"gdi", "chd", "cdi", "cue", "m3u"}, "Sega - Dreamcast", "flycast", true,
         false, {"jewel", 1.0, 0.08, 0.11, 0.88, "silver"}},
        {"ps1", "PS1", "playstation", {"cue", "toc", "m3u", "ccd", "pbp", "chd"}, "Sony - PlayStation",
         "mednafen_psx_hw", true, false, {"jewel", 1.0, 0.07, 0.11, 0.88, "black"}},
        {"ps2", "PS2", "playstation", {"iso", "chd", "cso", "zso", "cue", "bin", "mdf", "nrg", "gz"},
         "Sony - PlayStation 2", {}, true, true, {"keep", 0.72, 0.1, 0.11, 0.88, "silver"}},
        // PPSSPP can't read a playlist, so a chosen disc is handed over as itself.
        {"psp", "PSP", "playstation", {"iso", "cso", "pbp", "chd"}, "Sony - PlayStation Portable", "ppsspp", true,
         true, {"umd-case", 0.58, 0.14, 0.11, 0.8, "umd"}},
    };
    return list;
}

const QList<FamilyInfo> &Library::families() {
    static const QList<FamilyInfo> list{
        {"nintendo", "Nintendo"},
        {"handheld", "Game Boy & DS"},
        {"sega", "Sega"},
        {"playstation", "PlayStation"},
    };
    return list;
}

const SystemInfo *Library::systemById(const QString &id) {
    for (const auto &system : systems())
        if (system.id == id)
            return &system;
    return nullptr;
}

QString Library::withoutPatchName(QString name) {
    // "English" alone can be part of a real title, so it counts only with a
    // version or the word "patch" beside it.
    static const QRegularExpression patch(R"(\s+((english|eng)(\s+patch(\s+v?\d[\d.]*)?|\s+v?\d[\d.]*)|translated|translation|patched)\s*$)",
                                          QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression version(R"(\s+v\d+(\.\d+)*\s*$)", QRegularExpression::CaseInsensitiveOption);
    name.remove(patch);
    name.remove(version);
    return name;
}

QString Library::cleanTitle(const QString &baseName) {
    static const QRegularExpression tags(R"(\s*[\(\[][^\)\]]*[\)\]])");
    static const QRegularExpression disc(R"(\((Disc|Disk)\s*([0-9]+)[^\)]*\))", QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression article(R"(^(.*),\s*(The|A|An)(\s*-\s*.*|\s*:\s*.*)?$)");

    QString title = baseName;
    if (!title.contains(' '))
        title.replace('_', ' ');
    const auto discMatch = disc.match(title);
    title.remove(tags);
    title = withoutPatchName(title.simplified());

    // Catalog names file "The" at the end to sort; people read it at the front.
    const auto articleMatch = article.match(title);
    if (articleMatch.hasMatch())
        title = articleMatch.captured(2) + " " + articleMatch.captured(1) + articleMatch.captured(3);

    if (title.isEmpty())
        title = baseName;
    if (discMatch.hasMatch())
        title += QString::fromUtf8(" · Disc ") + discMatch.captured(2);
    return title;
}

QString Library::thumbnailRepo(const QString &system) {
    const auto *info = systemById(system);
    return info ? QString(info->thumbnailSystem).replace(' ', '_') : QString();
}

QStringList Library::thumbnailCandidates(const QString &baseName) {
    // The server's own rule for characters it can't keep in a file name.
    auto sanitize = [](QString name) {
        static const QRegularExpression unsafe(R"([&*/:`<>?\\|"])");
        return name.replace(unsafe, "_").simplified();
    };
    static const QRegularExpression brackets(R"(\s*\[[^\]]*\])");
    static const QRegularExpression parens(R"(\s*\([^\)]*\))");
    static const QRegularExpression firstParen(R"(^([^\(]*\([^\)]*\)))");
    static const QRegularExpression disc(R"(\s*\((Disc|Disk)\s*[0-9]+[^\)]*\))", QRegularExpression::CaseInsensitiveOption);

    QStringList names{baseName};
    QString withoutBrackets = baseName;
    withoutBrackets.remove(brackets);
    names << withoutBrackets;
    QString withoutDisc = withoutBrackets;
    withoutDisc.remove(disc);
    names << withoutDisc;
    const auto match = firstParen.match(withoutDisc);
    if (match.hasMatch())
        names << match.captured(1);

    // Hand-named files carry no region, so try the likely catalog spellings.
    QString bare = withoutDisc;
    bare.remove(parens);
    if (bare == withoutDisc) {
        for (const char *region : {"USA", "World", "Europe", "Japan"})
            names << QStringLiteral("%1 (%2)").arg(bare, QLatin1String(region));
    }

    QStringList result;
    for (const auto &name : names)
        result << sanitize(name);
    result.removeDuplicates();
    return result;
}

QStringList Library::scanFolder(const QString &directory, const QStringList &extensions) {
    QStringList files;
    QDirIterator it(directory, QDir::Files | QDir::Readable, QDirIterator::Subdirectories);
    while (it.hasNext()) {
        const QString path = it.next();
        const QFileInfo info(path);
        if (info.fileName().startsWith('.'))
            continue;
        if (extensions.contains(info.suffix().toLower()))
            files << info.absoluteFilePath();
    }

    QSet<QString> hidden;
    for (const auto &path : files) {
        const QString suffix = QFileInfo(path).suffix().toLower();
        if (suffix == "cue" || suffix == "m3u")
            for (const auto &referenced : referencedFiles(path))
                hidden.insert(referenced);
    }
    files.erase(std::remove_if(files.begin(), files.end(), [&](const QString &path) { return hidden.contains(path); }),
                files.end());
    return files;
}

QList<QStringList> Library::groupDiscs(const QStringList &files) {
    QList<QStringList> games;
    QMap<QString, QMap<int, QString>> sets;
    QSet<QString> unclear;
    for (const auto &path : files) {
        const QFileInfo info(path);
        const auto match = discTag().match(info.completeBaseName());
        if (!match.hasMatch()) {
            games << QStringList{path};
            continue;
        }
        QString name = info.completeBaseName();
        name.remove(discTag());
        const QString key = setFolder(info) + "/" + name.toCaseFolded();
        // Two copies of one disc, say an .iso and an .rvz, aren't a set.
        if (sets[key].contains(match.captured(1).toInt()))
            unclear.insert(key);
        sets[key].insert(match.captured(1).toInt(), path);
    }
    for (const auto &path : files) {
        const QFileInfo info(path);
        if (!discTag().match(info.completeBaseName()).hasMatch())
            continue;
        QString name = info.completeBaseName();
        name.remove(discTag());
        const QString key = setFolder(info) + "/" + name.toCaseFolded();
        if (unclear.contains(key) || sets.value(key).size() < 2)
            games << QStringList{path};
    }
    for (auto set = sets.cbegin(); set != sets.cend(); ++set)
        if (!unclear.contains(set.key()) && set->size() >= 2)
            games << set->values();
    return games;
}

Library::Library(const QString &gamesRoot, const QString &statePath, Artwork *artwork, QObject *parent)
    : QAbstractListModel(parent), m_gamesRoot(gamesRoot), m_stateDirectory(QFileInfo(statePath).absolutePath()),
      m_artwork(artwork),
      m_state(std::make_unique<QSettings>(statePath, QSettings::IniFormat)) {
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(800);
    connect(&m_debounce, &QTimer::timeout, this, &Library::rescan);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { m_debounce.start(); });
    if (m_artwork)
        connect(m_artwork, &Artwork::ready, this, &Library::applyArt);
    rescan();
}

void Library::armWatcher() {
    const auto paths = m_watcher.directories();
    if (!paths.isEmpty())
        m_watcher.removePaths(paths);
    // Watch up to the games folder too, so a folder made later is noticed.
    QStringList watch{m_gamesRoot, romsPath()};
    for (const auto &system : systems()) {
        watch << romsPath() + "/" + system.id;
        QDirIterator it(romsPath() + "/" + system.id, QDir::Dirs | QDir::NoDotAndDotDot, QDirIterator::Subdirectories);
        while (it.hasNext())
            watch << it.next();
    }
    for (const auto &path : watch)
        if (QFileInfo::exists(path))
            m_watcher.addPath(path);
}

void Library::rescan() {
    armWatcher();

    QList<Game> games;
    for (const auto &system : systems()) {
        const QStringList files = scanFolder(romsPath() + "/" + system.id, system.extensions);
        QList<QStringList> sets;
        if (system.discBased)
            sets = groupDiscs(files);
        else
            for (const auto &file : files)
                sets << QStringList{file};
        for (const auto &set : std::as_const(sets)) {
            // A set goes by its first disc, which keeps that disc's art and history.
            const QString &path = set.first();
            Game game;
            game.path = path;
            game.baseName = QFileInfo(path).completeBaseName();
            game.title = cleanTitle(game.baseName);
            game.system = system.id;
            if (set.size() > 1) {
                QString name = game.baseName;
                name.remove(discTag());
                game.title = cleanTitle(name);
                game.discs = set;
                game.discCount = set.size();
            } else if (system.discBased && path.endsWith(".m3u", Qt::CaseInsensitive)) {
                const QStringList listed = referencedFiles(path);
                if (listed.size() > 1) {
                    game.discs = listed;
                    game.discCount = listed.size();
                }
            }
            // Whichever disc was played last, from before they were grouped too.
            for (const auto &disc : set) {
                const QStringList played = m_state->value(stateKey(disc)).toString().split(',');
                if (played.size() == 2 && played[0].toLongLong() > game.lastPlayed) {
                    game.lastPlayed = played[0].toLongLong();
                    game.playCount = played[1].toInt();
                }
            }
            game.playSeconds = m_state->value(timeKey(path), 0).toLongLong();
            game.favourite = m_state->value(favouriteKey(path), false).toBool();
            if (m_artwork)
                game.art = m_artwork->cached(system.id, game.baseName);
            games << game;
        }
    }

    // Alphabetical, the way boxes stand on a shelf. Recently played does its
    // own ordering when it's shown.
    std::sort(games.begin(), games.end(), [](const Game &a, const Game &b) {
        return a.title.compare(b.title, Qt::CaseInsensitive) < 0;
    });

    beginResetModel();
    m_all = games;
    const bool shelfMoved = settleShelf();
    rebuildVisible();
    endResetModel();
    if (shelfMoved)
        emit shelfChanged();
    emit listChanged();

    if (m_artwork)
        for (const auto &game : std::as_const(m_all))
            if (game.art.isEmpty())
                m_artwork->request(game.path, game.system, game.baseName);
}

bool Library::settleShelf() {
    // A shelf that's gone (its last game deleted, or never there) gives way to
    // the nearest one still standing: below it first, then above.
    const QStringList order = shelfOrder();
    if (order.contains(m_shelf))
        return false;
    const QString before = m_shelf;
    const QString saved = m_shelf.isEmpty() ? m_state->value("shelf").toString() : QString();
    if (order.contains(saved)) {
        m_shelf = saved;
    } else if (order.isEmpty()) {
        m_shelf.clear();
    } else if (m_shelf.isEmpty()) {
        m_shelf = order.first();
    } else {
        const int place = placeOf(m_shelf);
        QString nearest = order.last();
        for (const auto &id : order)
            if (placeOf(id) > place) {
                nearest = id;
                break;
            }
        m_shelf = nearest;
    }
    return m_shelf != before;
}

QList<int> Library::gamesOn(const QString &shelf) const {
    QList<int> found;
    if (shelf == "favourites") {
        for (int i = 0; i < m_all.size(); ++i)
            if (m_all[i].favourite)
                found << i;
        return found;
    }
    if (shelf == "recent") {
        for (int i = 0; i < m_all.size(); ++i)
            if (m_all[i].lastPlayed > 0)
                found << i;
        std::stable_sort(found.begin(), found.end(),
                         [this](int a, int b) { return m_all[a].lastPlayed > m_all[b].lastPlayed; });
        if (found.size() > RecentLimit)
            found.resize(RecentLimit);
        return found;
    }
    for (int i = 0; i < m_all.size(); ++i)
        if (m_all[i].system == shelf)
            found << i;
    return found;
}

// What a console answers to in a search. Sega's go by their maker too, and the
// Genesis by the name it had everywhere else.
static QString searchName(const SystemInfo &system) {
    return system.label + " " + system.id + (system.family == "sega" ? " sega" : "")
        + (system.id == "genesis" ? " mega drive megadrive" : "");
}

QList<int> Library::searchMatches() const {
    QList<int> found;
    if (m_search.trimmed().isEmpty())
        return found;
    for (int i = 0; i < m_all.size(); ++i) {
        const auto *system = systemById(m_all[i].system);
        if (matches(m_search, m_all[i].title, system ? searchName(*system) : m_all[i].system))
            found << i;
    }
    // By title, and by place in the library where titles tie, so the order
    // of any two games is the same whatever else is in the list.
    std::sort(found.begin(), found.end(), [this](int a, int b) {
        const int order = m_all[a].title.compare(m_all[b].title, Qt::CaseInsensitive);
        return order != 0 ? order < 0 : a < b;
    });
    return found;
}

void Library::rebuildVisible() {
    m_visible = m_searching ? searchMatches() : gamesOn(m_shelf);
}

void Library::setSearching(bool searching) {
    if (searching == m_searching)
        return;
    beginResetModel();
    m_searching = searching;
    m_search.clear();
    rebuildVisible();
    endResetModel();
    emit searchChanged();
    emit listChanged();
}

void Library::setSearch(const QString &search) {
    if (search == m_search)
        return;
    m_search = search;
    if (!m_searching) {
        emit searchChanged();
        return;
    }
    // Typing another letter mostly keeps what's there. Rows that stay are left
    // alone, so a box that's still a match stands where it stood and doesn't
    // arrive all over again: only what no longer matches goes, and only what
    // newly matches comes in.
    const QList<int> next = searchMatches();
    for (int row = m_visible.size() - 1; row >= 0; --row) {
        if (next.contains(m_visible[row]))
            continue;
        beginRemoveRows({}, row, row);
        m_visible.removeAt(row);
        endRemoveRows();
    }
    for (int row = 0; row < next.size(); ++row) {
        if (row < m_visible.size() && m_visible[row] == next[row])
            continue;
        beginInsertRows({}, row, row);
        m_visible.insert(row, next[row]);
        endInsertRows();
    }
    emit searchChanged();
    emit listChanged();
}

QVariantList Library::searchConsoles() const {
    QVariantList result;
    if (!m_searching || m_search.trimmed().isEmpty())
        return result;
    for (const auto &id : shelfOrder()) {
        const auto *system = systemById(id);
        if (system && matches(m_search, searchName(*system), QString()))
            result << QVariantMap{{"id", id}, {"label", system->label}, {"count", countFor(id)}};
    }
    return result;
}

QString Library::comparable(QString title) {
    static const QRegularExpression leading(R"(^(the|a|an)\s+)", QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression trailing(R"(,\s*(the|a|an)\b)", QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression notWord(R"([^\p{L}\p{N}]+)", QRegularExpression::UseUnicodePropertiesOption);
    title.remove(trailing);
    title.remove(leading);
    title.replace("&", " and ");
    title.remove('\'');
    title.replace(notWord, " ");
    QStringList words = title.simplified().toLower().split(' ', Qt::SkipEmptyParts);
    // Lone I and X stay words: Mega Man X isn't Mega Man 10.
    static const QHash<QString, QString> numerals{{"ii", "2"},  {"iii", "3"}, {"iv", "4"},  {"v", "5"},   {"vi", "6"},  {"vii", "7"},
                                                  {"viii", "8"}, {"ix", "9"},  {"xi", "11"}, {"xii", "12"}, {"xiii", "13"}};
    for (auto &word : words)
        word = numerals.value(word, word);
    return words.join(' ');
}

namespace {
// Lower case, accents off, and anything that isn't a letter or a number a space.
QString plainWords(const QString &text) {
    QString plain;
    for (const QChar c : text.normalized(QString::NormalizationForm_KD)) {
        // An apostrophe doesn't split a word: "links" finds Link's.
        if (c.isMark() || c == QChar('\'') || c == QChar(0x2019))
            continue;
        plain += c.isLetterOrNumber() ? c.toLower() : QChar(' ');
    }
    return plain.simplified();
}
}

bool Library::matches(const QString &query, const QString &title, const QString &console) {
    const QStringList typed = plainWords(query).split(' ', Qt::SkipEmptyParts);
    if (typed.isEmpty())
        return false;
    const QStringList plain = plainWords(title + " " + console).split(' ', Qt::SkipEmptyParts);
    // With numerals as numbers, for whole words only: 7 is VII, but "v" on its
    // way to "vagrant" isn't 5.
    const QStringList counted = comparable(plainWords(title)).split(' ', Qt::SkipEmptyParts);
    // From the start of a word: "me" is Metroid and Mega Man, not every GameCube game.
    const auto begins = [&plain](const QString &word) {
        return std::any_of(plain.begin(), plain.end(), [&word](const QString &have) { return have.startsWith(word); });
    };
    for (const auto &word : typed)
        if (!begins(word) && !counted.contains(comparable(word)))
            return false;
    return true;
}

int Library::placeOf(const QString &shelf) {
    if (shelf == "recent")
        return 0;
    if (shelf == "favourites")
        return 1;
    for (int i = 0; i < systems().size(); ++i)
        if (systems()[i].id == shelf)
            return i + 2;
    return -1;
}

QString Library::familyOf(const QString &shelf) const {
    // Your own two shelves go together at the top.
    if (shelf == "recent" || shelf == "favourites")
        return "recent";
    const auto *system = systemById(shelf);
    return system ? system->family : QString();
}

int Library::countFor(const QString &shelf) const {
    return gamesOn(shelf).size();
}

QStringList Library::shelfOrder() const {
    QStringList order;
    if (countFor("recent") > 0)
        order << "recent";
    if (countFor("favourites") > 0)
        order << "favourites";
    for (const auto &system : systems())
        if (countFor(system.id) > 0)
            order << system.id;
    return order;
}

void Library::setShelf(const QString &shelf) {
    if (shelf == m_shelf || !shelfOrder().contains(shelf))
        return;
    beginResetModel();
    m_shelf = shelf;
    rebuildVisible();
    endResetModel();
    m_state->setValue("shelf", shelf);
    emit shelfChanged();
    emit listChanged();
}

QString Library::shelfAfter(int delta) const {
    const QStringList order = shelfOrder();
    const int at = order.indexOf(m_shelf), count = int(order.size());
    // Round and round: past the last one is the first.
    return at < 0 || count < 2 ? QString() : order[((at + delta) % count + count) % count];
}

QString Library::familyShelfAfter(int delta) const {
    // The first shelf of each family, top to bottom.
    QStringList firsts;
    QString lastFamily;
    for (const auto &id : shelfOrder())
        if (familyOf(id) != lastFamily) {
            lastFamily = familyOf(id);
            firsts << id;
        }
    int at = -1;
    for (int i = 0; i < firsts.size(); ++i)
        if (familyOf(firsts[i]) == familyOf(m_shelf))
            at = i;
    const int count = int(firsts.size());
    return at < 0 || count < 2 ? QString() : firsts[((at + delta) % count + count) % count];
}

bool Library::stepShelf(int delta) {
    const QString to = shelfAfter(delta);
    if (to.isEmpty())
        return false;
    setShelf(to);
    return true;
}

bool Library::stepFamily(int delta) {
    const QString to = familyShelfAfter(delta);
    if (to.isEmpty())
        return false;
    setShelf(to);
    return true;
}

QString Library::shelfLabel() const {
    if (m_shelf == "recent")
        return tr("Recently played");
    if (m_shelf == "favourites")
        return tr("Favourites");
    const auto *system = systemById(m_shelf);
    return system ? system->label : QString();
}

QVariantList Library::shelves() const {
    QVariantList result;
    for (const auto &id : shelfOrder()) {
        const auto *system = systemById(id);
        result << QVariantMap{{"id", id},
                              {"label", system ? system->label : id == "favourites" ? tr("Favourites") : tr("Recently played")},
                              {"count", countFor(id)},
                              {"family", familyOf(id)}};
    }
    return result;
}

QVariantList Library::peek(const QString &shelf, int limit) const {
    QVariantList result;
    for (int i : gamesOn(shelf)) {
        if (result.size() >= limit)
            break;
        const Game &game = m_all[i];
        result << QVariantMap{{"title", game.title}, {"art", game.art}, {"hue", hueFor(game.title)},
                              {"system", game.system}};
    }
    return result;
}

QVariantMap Library::glimpse(const QString &shelf, const QString &path, int beside) const {
    const QList<int> games = gamesOn(shelf);
    int at = 0;
    for (int i = 0; i < games.size(); ++i)
        if (m_all[games[i]].path == path)
            at = i;
    QVariantList near;
    const int first = std::max(0, at - beside), last = std::min(int(games.size()) - 1, at + beside);
    for (int i = first; i <= last; ++i) {
        const Game &game = m_all[games[i]];
        const auto *system = systemById(game.system);
        near << QVariantMap{{"title", game.title}, {"system", game.system}, {"systemLabel", system ? system->label : QString()},
                            {"path", game.path}, {"art", game.art}, {"lastPlayed", game.lastPlayed}, {"hue", hueFor(game.title)},
                            {"discs", game.discCount}, {"sealed", game.sealed()}, {"favourite", game.favourite}};
    }
    return {{"games", near}, {"at", at - first}, {"count", int(games.size())}};
}

// Height over width of each console's picture, as art/consoles/render.mjs prints it.
static double consoleRatio(const QString &id) {
    static const QHash<QString, double> ratios{
        {"dreamcast", 0.7316}, {"genesis", 0.6033}, {"gba", 0.5761}, {"gbc", 1.6737},
        {"gb", 1.6121}, {"gc", 1.0682}, {"n64", 0.5700}, {"nds", 0.8628}, {"nes", 0.5373},
        {"ps1", 0.4240}, {"ps2", 1.6841}, {"psp", 0.4441}, {"snes", 0.7892}, {"wii", 1.1628}};
    return ratios.value(id, 0.6);
}

QString Library::consoleArt(const QString &id, const QString &kind) const {
    if (!systemById(id))
        return {};
    return "qrc:/consoles/" + (kind == "small" ? "small/" + id : id) + ".png";
}

QVariantMap Library::look(const QString &id) const {
    const auto *system = systemById(id);
    const SystemLook look = system ? system->look : SystemLook{"keep", 0.72, 0.1, 0.11, 0.88, "silver"};
    // How wide each console's drawing stands, against the others, so a Game Boy
    // is small beside a PS1 wherever consoles are drawn.
    static const QHash<QString, int> consoleWidths{{"nes", 300}, {"snes", 296}, {"n64", 300}, {"gc", 200},
                                                   {"wii", 188}, {"gb", 102},   {"gbc", 94},  {"gba", 188},
                                                   {"nds", 172}, {"ps1", 300},  {"ps2", 134}, {"psp", 216},
                                                   {"genesis", 300}, {"dreamcast", 236}};
    static const QHash<QString, double> footprints{{"gba", 0.6}, {"psp", 0.66}, {"gbc", 0.84}, {"gb", 0.88}, {"nes", 0.88},
                                                    {"genesis", 0.92}, {"dreamcast", 0.86}};
    return {{"form", look.form},          {"coverAspect", look.coverAspect}, {"thickness", look.thickness},
            {"gloss", look.gloss},        {"discSize", look.discSize},       {"disc", look.disc},
            {"consoleWidth", consoleWidths.value(id, 200)},
            // How much of its width meets the shelf, for its shadow.
            {"footprint", footprints.value(id, 0.96)},
            {"consoleRatio", consoleRatio(id)},
            {"holds", look.disc.isEmpty() ? "cart" : look.disc == "umd" ? "umd" : "disc"}};
}

QColor Library::edgeColour(const QString &art) const {
    static QHash<QString, QColor> known;
    const auto found = known.constFind(art);
    if (found != known.constEnd())
        return *found;
    const QImage cover(art);
    if (cover.isNull())
        return QColor("#444444");
    const QImage edge = cover.copy(0, 0, qMax(1, cover.width() / 25), cover.height()).convertToFormat(QImage::Format_RGB32);
    qint64 red = 0, green = 0, blue = 0;
    for (int y = 0; y < edge.height(); ++y)
        for (int x = 0; x < edge.width(); ++x) {
            const QRgb pixel = edge.pixel(x, y);
            red += qRed(pixel);
            green += qGreen(pixel);
            blue += qBlue(pixel);
        }
    const qint64 count = qint64(edge.width()) * edge.height();
    return *known.insert(art, QColor(int(red / count), int(green / count), int(blue / count)));
}

QStringList Library::printedTitle(const QString &title) {
    const int dash = title.indexOf(" - ");
    if (dash <= 0)
        return {title};
    return {title.left(dash).trimmed(), title.mid(dash + 3).trimmed()};
}

static double brightness(const QColor &colour) {
    const auto linear = [](double c) { return c <= 0.03928 ? c / 12.92 : std::pow((c + 0.055) / 1.055, 2.4); };
    return 0.2126 * linear(colour.redF()) + 0.7152 * linear(colour.greenF()) + 0.0722 * linear(colour.blueF());
}

static double contrast(const QColor &a, const QColor &b) {
    const double x = brightness(a), y = brightness(b);
    return (qMax(x, y) + 0.05) / (qMin(x, y) + 0.05);
}

QVariantMap Library::printed(const QString &art, const QString &system, const QColor &ground) const {
    static QHash<QString, QVariantMap> known;
    const QString key = art + '|' + system + '|' + (ground.isValid() ? ground.name() : QString());
    const auto found = known.constFind(key);
    if (found != known.constEnd())
        return *found;

    // How much of the cover is the console's own strip, down the left or across the top.
    static const QHash<QString, double> left{{"gb", 0.21},      {"gbc", 0.19}, {"gba", 0.24}, {"nds", 0.14},
                                             {"genesis", 0.19}, {"ps1", 0.17}, {"dreamcast", 0.15}};
    static const QHash<QString, double> top{{"gc", 0.12}, {"wii", 0.12}, {"ps2", 0.1}, {"psp", 0.17}};
    const QImage cover(art);
    if (cover.isNull())
        return {};
    const int x = int(cover.width() * left.value(system)), y = int(cover.height() * top.value(system));
    const QImage small = cover.copy(x, y, cover.width() - x, cover.height() - y)
                             .scaled(72, 72, Qt::IgnoreAspectRatio, Qt::SmoothTransformation)
                             .convertToFormat(QImage::Format_RGB32);

    struct Shade { double red = 0, green = 0, blue = 0, near = 0; int count = 0; };
    QHash<int, Shade> shades;
    for (int row = 0; row < small.height(); ++row)
        for (int column = 0; column < small.width(); ++column) {
            const QRgb pixel = small.pixel(column, row);
            Shade &shade = shades[(qRed(pixel) / 43) * 36 + (qGreen(pixel) / 43) * 6 + qBlue(pixel) / 43];
            shade.red += qRed(pixel);
            shade.green += qGreen(pixel);
            shade.blue += qBlue(pixel);
            ++shade.count;
            // What's by the corner is what runs on around it.
            shade.near += column < 18 ? 3 : 1;
        }
    QList<int> order = shades.keys();
    std::sort(order.begin(), order.end());
    const auto colourOf = [](const Shade &s) {
        return QColor(int(s.red / s.count), int(s.green / s.count), int(s.blue / s.count));
    };

    QColor paper;
    double best = -1;
    for (const int bin : std::as_const(order)) {
        const QColor colour = colourOf(shades[bin]);
        const double score = shades[bin].near * (0.7 + colour.hsvSaturationF() * colour.valueF());
        if (score > best) {
            best = score;
            paper = colour;
        }
    }
    const QColor base = ground.isValid() ? ground : paper;
    const QColor light("#f6f4ee"), dark("#17171a");
    const QColor ink = contrast(light, base) >= contrast(dark, base) * 0.6 ? light : dark;
    QColor accent = ink;
    best = 0;
    for (const int bin : std::as_const(order)) {
        const Shade &shade = shades[bin];
        QColor colour = colourOf(shade);
        // A speck isn't a colour of the cover, and a dull one isn't worth lettering in.
        if (shade.count < 26 || colour.hsvSaturationF() < 0.5 || colour.valueF() < 0.3)
            continue;
        // Lettering is printed brighter than the picture's shadows, and always
        // on the same side of the paper as plain ink would be.
        if (ink == light)
            colour = QColor::fromHsvF(qMax(0.0f, colour.hsvHueF()), colour.hsvSaturationF(), qMax(0.92f, colour.valueF()));
        if (contrast(colour, base) < 4.2 || (brightness(colour) > brightness(base)) != (ink == light))
            continue;
        const double score = std::sqrt(shade.count) * colour.hsvSaturationF() * std::sqrt(contrast(colour, base));
        if (score > best) {
            best = score;
            accent = colour;
        }
    }
    return *known.insert(key, QVariantMap{{"paper", paper}, {"ink", ink}, {"accent", accent}});
}

QVariantList Library::lineup(const QString &family) const {
    QVariantList result;
    for (const auto &system : systems())
        if (family.isEmpty() || system.family == family)
            result << QVariantMap{{"id", system.id}, {"label", system.label}, {"family", system.family}};
    return result;
}

int Library::rowCount(const QModelIndex &parent) const {
    return parent.isValid() ? 0 : m_visible.size();
}

int Library::hueFor(const QString &title) const {
    // Stable per title, so a game's placeholder cover never changes colour.
    return qHash(title, 7) % 360;
}

QVariant Library::data(const QModelIndex &index, int role) const {
    if (!index.isValid() || index.row() >= m_visible.size())
        return {};
    const Game &game = m_all[m_visible[index.row()]];
    switch (role) {
    case TitleRole: return game.title;
    case SystemRole: return game.system;
    case SystemLabelRole: {
        const auto *system = systemById(game.system);
        return system ? system->label : game.system;
    }
    case PathRole: return game.path;
    case ArtRole: return game.art;
    case LastPlayedRole: return game.lastPlayed;
    case HueRole: return hueFor(game.title);
    case DiscsRole: return game.discCount;
    case SealedRole: return game.sealed();
    case FavouriteRole: return game.favourite;
    default: return {};
    }
}

QHash<int, QByteArray> Library::roleNames() const {
    return {{TitleRole, "title"},   {SystemRole, "system"},       {SystemLabelRole, "systemLabel"}, {PathRole, "path"},
            {ArtRole, "art"},       {LastPlayedRole, "lastPlayed"}, {HueRole, "hue"},
            {DiscsRole, "discs"},   {SealedRole, "sealed"},       {FavouriteRole, "favourite"}};
}

int Library::indexOfPath(const QString &path) const {
    for (int row = 0; row < m_visible.size(); ++row)
        if (m_all[m_visible[row]].path == path)
            return row;
    return -1;
}

QVariantMap Library::gameAt(int row) const {
    if (row < 0 || row >= m_visible.size())
        return {};
    const QModelIndex at = index(row);
    return {{"title", data(at, TitleRole)},
            {"system", data(at, SystemRole)},
            {"systemLabel", data(at, SystemLabelRole)},
            {"path", data(at, PathRole)},
            {"art", data(at, ArtRole)},
            {"lastPlayed", data(at, LastPlayedRole)},
            {"hue", data(at, HueRole)},
            {"discs", data(at, DiscsRole)},
            {"playCount", m_all[m_visible[row]].playCount},
            {"playSeconds", m_all[m_visible[row]].playSeconds},
            {"favourite", data(at, FavouriteRole)},
            {"sealed", data(at, SealedRole)},
            {"fileName", QFileInfo(m_all[m_visible[row]].path).fileName()},
            {"discFiles", m_all[m_visible[row]].discs},
            {"lastDisc", lastDisc(m_all[m_visible[row]])}};
}

int Library::lastDisc(const Game &game) const {
    const int disc = m_state->value(discKey(game.path), 0).toInt();
    return disc >= 0 && disc < game.discs.size() ? disc : 0;
}

QString Library::launchPathFor(const QString &path, int disc) const {
    for (const auto &game : m_all) {
        if (game.path != path)
            continue;
        if (game.discs.isEmpty())
            return path;
        const int chosen = disc >= 0 && disc < game.discs.size() ? disc : lastDisc(game);
        const auto *system = systemById(game.system);
        if (system && system->bootsDiscFile)
            return game.discs[chosen];

        QStringList order = game.discs;
        // These start on a disc by RetroArch's own note, keeping the order.
        if (game.system != "ps1" && game.system != "dreamcast")
            std::rotate(order.begin(), order.begin() + chosen, order.end());
        if (path.endsWith(".m3u", Qt::CaseInsensitive) && order == game.discs)
            return path;

        // Named after the game's own file, because RetroArch names saves after what
        // it loads, and those saves should still be there.
        const QString folder = m_stateDirectory + "/discs/" + QString::fromLatin1(QCryptographicHash::hash(path.toUtf8(), QCryptographicHash::Sha1).toHex().left(12));
        QDir().mkpath(folder);
        QSaveFile playlist(folder + "/" + game.baseName + ".m3u");
        if (!playlist.open(QIODevice::WriteOnly) || playlist.write(order.join('\n').toUtf8() + '\n') < 0 || !playlist.commit())
            return path;
        return playlist.fileName();
    }
    return path;
}

void Library::markPlayed(const QString &path, int disc) {
    for (auto &game : m_all) {
        if (game.path != path)
            continue;
        game.lastPlayed = QDateTime::currentMSecsSinceEpoch();
        ++game.playCount;
        m_state->setValue(stateKey(path), QStringLiteral("%1,%2").arg(game.lastPlayed).arg(game.playCount));
        if (disc >= 0)
            m_state->setValue(discKey(path), disc);
        m_state->sync();
        const int row = indexOfPath(path);
        if (row >= 0)
            emit dataChanged(index(row), index(row), {LastPlayedRole, SealedRole});
        // Recently played changes, but the shelf you're on keeps its order
        // under you until you leave it.
        emit listChanged();
        return;
    }
}

void Library::addPlayTime(const QString &path, qint64 seconds) {
    if (seconds <= 0)
        return;
    for (auto &game : m_all) {
        if (game.path != path)
            continue;
        game.playSeconds += seconds;
        m_state->setValue(timeKey(path), game.playSeconds);
        m_state->sync();
        return;
    }
}

bool Library::toggleFavourite(const QString &path) {
    for (auto &game : m_all) {
        if (game.path != path)
            continue;
        const bool favourite = !game.favourite;
        // Taken off the shelf you're looking at, so it goes from under you.
        const bool fromHere = m_shelf == "favourites" && !m_searching;
        if (fromHere)
            beginResetModel();
        game.favourite = favourite;
        if (favourite)
            m_state->setValue(favouriteKey(path), true);
        else
            m_state->remove(favouriteKey(path));
        m_state->sync();
        // Even while searching: the shelf to go back to may be the one that went.
        const bool shelfMoved = settleShelf();
        if (fromHere) {
            rebuildVisible();
            endResetModel();
        } else if (const int row = indexOfPath(path); row >= 0) {
            emit dataChanged(index(row), index(row), {FavouriteRole});
        }
        if (shelfMoved)
            emit shelfChanged();
        emit listChanged();
        return favourite;
    }
    return false;
}

QString Library::coreName(const QString &core) {
    static const QHash<QString, QString> names{{"mesen", "Mesen"},       {"snes9x", "Snes9x"},
                                               {"parallel_n64", "ParaLLEl N64"}, {"gambatte", "Gambatte"},
                                               {"mgba", "mGBA"},         {"melonds", "melonDS"},
                                               {"mednafen_psx_hw", "Beetle PSX HW"}, {"ppsspp", "PPSSPP"},
                                               {"dolphin", "Dolphin"},   {"genesis_plus_gx", "Genesis Plus GX"},
                                               {"flycast", "Flycast"}};
    return names.value(core, core);
}

qint64 Library::runtimeInLog(const QByteArray &log) {
    const QStringList parts = QJsonDocument::fromJson(log).object().value("runtime").toString().split(':');
    if (parts.size() != 3)
        return 0;
    qint64 seconds = 0;
    for (const auto &part : parts) {
        bool number = false;
        const int value = part.toInt(&number);
        if (!number || value < 0)
            return 0;
        seconds = seconds * 60 + value;
    }
    return seconds;
}

void Library::takeRuntimeLogs(const QString &folder) {
    if (!QFileInfo(folder).isDir())
        return;
    bool changed = false;
    for (auto &game : m_all) {
        const auto *system = systemById(game.system);
        if (!system || system->core.isEmpty() || m_state->contains(timeKey(game.path)))
            continue;
        QFile log(folder + "/" + coreName(system->core) + "/" + game.baseName + ".lrtl");
        if (log.size() > 64 * 1024 || !log.open(QIODevice::ReadOnly))
            continue;
        const qint64 seconds = runtimeInLog(log.readAll());
        if (seconds <= 0)
            continue;
        game.playSeconds = seconds;
        m_state->setValue(timeKey(game.path), seconds);
        changed = true;
    }
    if (!changed)
        return;
    m_state->sync();
    if (!m_visible.isEmpty())
        emit dataChanged(index(0), index(m_visible.size() - 1), {SealedRole});
}

void Library::applyArt(const QString &path, const QString &art) {
    for (auto &game : m_all) {
        if (game.path != path)
            continue;
        game.art = art;
        const int row = indexOfPath(path);
        if (row >= 0)
            emit dataChanged(index(row), index(row), {ArtRole});
        emit artChanged();
        return;
    }
}
