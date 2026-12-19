#include "library.h"

#include "artwork.h"

#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QMap>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSet>
#include <QTextStream>
#include <algorithm>

namespace {
QString stateKey(const QString &path) {
    return "played/" + QString::fromLatin1(QCryptographicHash::hash(path.toUtf8(), QCryptographicHash::Sha1).toHex());
}

QString discKey(const QString &path) {
    return "disc/" + QString::fromLatin1(QCryptographicHash::hash(path.toUtf8(), QCryptographicHash::Sha1).toHex());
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

const QRegularExpression &discTag() {
    static const QRegularExpression tag(R"(\s*\((?:Disc|Disk)\s*([0-9]+)[^\)]*\))", QRegularExpression::CaseInsensitiveOption);
    return tag;
}
}

const QList<SystemInfo> &Library::systems() {
    // Looks: form, cover aspect, thickness, gloss, disc size, disc.
    const SystemLook cartridgeBox{"cart-box", 1.36, 0.17, 0.05, 0, {}};
    const SystemLook handheldBox{"small-box", 0.8, 0.2, 0.05, 0, {}};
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
        {"ps1", "PS1", "playstation", {"cue", "toc", "m3u", "ccd", "pbp", "chd"}, "Sony - PlayStation",
         "mednafen_psx_hw", true, false, {"jewel", 1.0, 0.07, 0.11, 0.88, "black"}},
        {"ps2", "PS2", "playstation", {"iso", "chd", "cso", "zso", "cue", "bin", "mdf", "nrg", "gz"},
         "Sony - PlayStation 2", {}, true, true, {"keep", 0.72, 0.1, 0.11, 0.88, "silver"}},
        // PPSSPP can't read a playlist, so a chosen disc is handed over as itself.
        {"psp", "PSP", "playstation", {"iso", "cso", "pbp", "chd"}, "Sony - PlayStation Portable", "ppsspp", true,
         true, {"umd-case", 0.58, 0.1, 0.11, 0.8, "umd"}},
    };
    return list;
}

const QList<FamilyInfo> &Library::families() {
    static const QList<FamilyInfo> list{
        {"nintendo", "Nintendo"},
        {"handheld", "Game Boy & DS"},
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
        const QString key = info.absolutePath() + "/" + name.toCaseFolded();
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
        const QString key = info.absolutePath() + "/" + name.toCaseFolded();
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
            if (m_artwork)
                game.art = m_artwork->cached(system.id, game.baseName);
            games << game;
        }
    }

    // Most recently played first, then alphabetical, so the games you're in
    // the middle of are always within reach.
    std::sort(games.begin(), games.end(), [](const Game &a, const Game &b) {
        if (a.lastPlayed != b.lastPlayed)
            return a.lastPlayed > b.lastPlayed;
        return a.title.compare(b.title, Qt::CaseInsensitive) < 0;
    });

    beginResetModel();
    m_all = games;
    // A shelf whose last game just went falls back to its family, then to All.
    // One opened empty on purpose stays, with its hint about where games go.
    bool shelfMoved = false;
    if (m_shelfHadGames && !m_shelf.isEmpty() && countFor(m_shelf) == 0) {
        const QString family = "family:" + familyOf(m_shelf);
        m_shelf = m_shelf != family && countFor(family) > 0 ? family : QString();
        shelfMoved = true;
    }
    m_shelfHadGames = countFor(m_shelf) > 0;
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

void Library::rebuildVisible() {
    m_visible.clear();
    for (int i = 0; i < m_all.size(); ++i) {
        const QString &system = m_all[i].system;
        if (m_shelf.isEmpty() || system == m_shelf || m_shelf == "family:" + familyOf(system))
            m_visible << i;
    }
}

QString Library::familyOf(const QString &shelf) const {
    if (shelf.startsWith("family:"))
        return shelf.mid(7);
    const auto *system = systemById(shelf);
    return system ? system->family : QString();
}

int Library::countFor(const QString &shelf) const {
    if (shelf.isEmpty())
        return m_all.size();
    const bool family = shelf.startsWith("family:");
    return std::count_if(m_all.begin(), m_all.end(), [&](const Game &game) {
        return family ? "family:" + familyOf(game.system) == shelf : game.system == shelf;
    });
}

void Library::setShelf(const QString &shelf) {
    if (shelf == m_shelf)
        return;
    beginResetModel();
    m_shelf = shelf;
    m_shelfHadGames = countFor(shelf) > 0;
    rebuildVisible();
    endResetModel();
    emit shelfChanged();
    emit listChanged();
}

QStringList Library::familyOrder() const {
    QStringList order{QString()};
    for (const auto &family : families())
        if (countFor("family:" + family.id) > 0)
            order << "family:" + family.id;
    return order;
}

QStringList Library::systemOrder(const QString &family) const {
    QStringList order{"family:" + family};
    for (const auto &system : systems())
        if (system.family == family && countFor(system.id) > 0)
            order << system.id;
    return order;
}

void Library::stepFamily(int delta) {
    const QStringList order = familyOrder();
    // From a system, the family it's in is where stepping starts from.
    const QString family = familyOf(m_shelf);
    const QString from = family.isEmpty() ? QString() : "family:" + family;
    int at = order.indexOf(from);
    if (at < 0)
        // Its family has no games: step as if from where it would stand.
        at = 0;
    setShelf(order[(at + delta + order.size()) % order.size()]);
}

void Library::stepSystem(int delta) {
    const QString family = familyOf(m_shelf);
    if (family.isEmpty())
        return;
    const QStringList order = systemOrder(family);
    // A family with games on one system only has nothing to step between.
    if (order.size() < 3)
        return;
    const int at = std::max(0, int(order.indexOf(m_shelf)));
    setShelf(order[(at + delta + order.size()) % order.size()]);
}

QVariantList Library::shelves() const {
    QVariantList result;
    result << QVariantMap{{"id", QString()}, {"label", tr("All")}, {"count", m_all.size()}};
    const QString current = familyOf(m_shelf);
    for (const auto &family : families()) {
        const int count = countFor("family:" + family.id);
        // An empty family is left out, unless you're on it.
        if (count > 0 || family.id == current)
            result << QVariantMap{{"id", "family:" + family.id}, {"label", family.label}, {"count", count}};
    }
    return result;
}

QVariantList Library::systemShelves() const {
    const QString family = familyOf(m_shelf);
    if (family.isEmpty())
        return {};
    QVariantList result;
    int withGames = 0;
    for (const auto &system : systems()) {
        if (system.family != family)
            continue;
        const int count = countFor(system.id);
        withGames += count > 0;
        if (count > 0 || system.id == m_shelf)
            result << QVariantMap{{"id", system.id}, {"label", system.label}, {"count", count}};
    }
    // One system alone, and you're on the family or that system: nothing to choose.
    if (result.size() < 2 && withGames < 2)
        return {};
    for (const auto &info : families())
        if (info.id == family)
            result.prepend(QVariantMap{{"id", "family:" + family}, {"label", tr("All %1").arg(info.label)},
                                       {"count", countFor("family:" + family)}});
    return result;
}

QVariantMap Library::look(const QString &id) const {
    const auto *system = systemById(id);
    const SystemLook look = system ? system->look : SystemLook{"keep", 0.72, 0.1, 0.11, 0.88, "silver"};
    return {{"form", look.form},          {"coverAspect", look.coverAspect}, {"thickness", look.thickness},
            {"gloss", look.gloss},        {"discSize", look.discSize},       {"disc", look.disc}};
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
    default: return {};
    }
}

QHash<int, QByteArray> Library::roleNames() const {
    return {{TitleRole, "title"},   {SystemRole, "system"},       {SystemLabelRole, "systemLabel"}, {PathRole, "path"},
            {ArtRole, "art"},       {LastPlayedRole, "lastPlayed"}, {HueRole, "hue"},
            {DiscsRole, "discs"}};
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
        if (game.system != "ps1")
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
            emit dataChanged(index(row), index(row), {LastPlayedRole});
        return;
    }
}

void Library::applyArt(const QString &path, const QString &art) {
    for (auto &game : m_all) {
        if (game.path != path)
            continue;
        game.art = art;
        const int row = indexOfPath(path);
        if (row >= 0)
            emit dataChanged(index(row), index(row), {ArtRole});
        return;
    }
}
