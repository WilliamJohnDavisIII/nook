#include "artwork.h"

#include "library.h"

#include <QCoreApplication>
#include <QCryptographicHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QSaveFile>
#include <QHash>
#include <QUrl>
#include <utility>

namespace {
constexpr int MaxConcurrent = 4;
constexpr qint64 MissRetrySeconds = 7 * 24 * 60 * 60;
constexpr qint64 MaxImageBytes = 16 * 1024 * 1024;

// The title with tags gone and any subtitle kept apart: a server name uses
// " - " or an underscore where the title had a colon.
struct Titled {
    QString whole;
    QString main;
};
Titled titled(QString name) {
    static const QRegularExpression tags(R"(\s*[\(\[].*$)");
    static const QRegularExpression subtitle(R"(\s+-\s+|_\s+|:\s+)");
    name.remove(tags);
    return {Library::comparable(name), Library::comparable(name.section(subtitle, 0, 0))};
}

constexpr qint64 CatalogFreshSeconds = 7 * 24 * 60 * 60;
// Asked again after this long without an answer, then again, then every half hour.
constexpr int RetryMinutes[] = {2, 10, 30};
}

QStringList Artwork::parseCatalog(const QByteArray &indexPage) {
    static const QRegularExpression link(R"re(href="([^"/?]+)\.png")re");
    QStringList names;
    auto matches = link.globalMatch(QString::fromUtf8(indexPage));
    while (matches.hasNext())
        names << QUrl::fromPercentEncoding(matches.next().captured(1).toUtf8());
    return names;
}

QString Artwork::closestBoxart(const QString &baseName, const QStringList &catalog) {
    static const QRegularExpression unofficial(R"(\((Beta|Proto|Demo|Sample|Aftermarket|Unl|Pirate|Kiosk)[^)]*\)|\[(Hack|h\d))", QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression laterDisc(R"(\(Dis[ck]\s*([2-9])[^)]*\))", QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression translationTag(R"(\(T\)|\[T[-+])", QRegularExpression::CaseInsensitiveOption);

    const QString title = Library::withoutPatchName(baseName);
    const bool wantsTranslation = title != baseName || baseName.contains(translationTag);
    const Titled wanted = titled(title);
    if (wanted.whole.isEmpty())
        return {};

    QString best;
    int bestScore = 0;
    for (const auto &name : catalog) {
        // The whole title first. Then a subtitle on either side: "Dragon Quest V"
        // can be "Dragon Quest V - The Heavenly Bride". It takes words matching in
        // full, so it can never be "Dragon Quest VI" or "Super Mario RPG Deluxe".
        const Titled candidate = titled(name);
        int score = candidate.whole == wanted.whole ? 1000
                    : candidate.main == wanted.whole ? 500
                    : candidate.whole == wanted.main ? 300
                                                     : 0;
        if (score == 0)
            continue;
        for (const auto &[region, points] : {std::pair{"(USA", 40}, {"(World", 30}, {"(Europe", 20}, {"(Japan", 10}})
            if (name.contains(QLatin1String(region))) {
                score += points;
                break;
            }
        if (name.contains(unofficial))
            score -= 300;
        if (name.contains(laterDisc))
            score -= 50;
        if (name.contains("[T-"))
            score += wantsTranslation ? 60 : -60;
        if (score > bestScore || (score == bestScore && name.size() < best.size())) {
            bestScore = score;
            best = name;
        }
    }
    return best;
}

QStringList Artwork::parseGitHubTree(const QByteArray &json) {
    QStringList names;
    const auto entries = QJsonDocument::fromJson(json).object().value("tree").toArray();
    for (const auto &value : entries) {
        const QJsonObject entry = value.toObject();
        const QString path = entry.value("path").toString();
        if (entry.value("type").toString() == "blob" && path.endsWith(".png", Qt::CaseInsensitive) && !path.contains('/'))
            names << path.chopped(4);
    }
    return names;
}

QString Artwork::gitHubTreeId(const QByteArray &json, const QString &folder) {
    const auto entries = QJsonDocument::fromJson(json).object().value("tree").toArray();
    for (const auto &value : entries) {
        const QJsonObject entry = value.toObject();
        if (entry.value("type").toString() == "tree" && entry.value("path").toString() == folder)
            return entry.value("sha").toString();
    }
    return {};
}

Artwork::Step Artwork::nextStep(Outcome outcome, bool namesLeft, bool sourcesLeft, bool searched) {
    if (outcome == Outcome::Picture)
        return Step::Done;
    // "Not there" under one name says nothing about the next name.
    if (outcome == Outcome::NotThere && namesLeft)
        return Step::NextName;
    // A source that's down, or that has none of the names: the next one may.
    if (sourcesLeft)
        return Step::NextSource;
    // Nobody had it by name. The list of what exists decides, and only it can
    // say there's no art; without one this is "ask again later".
    return searched ? Step::Later : Step::Search;
}

Artwork::Artwork(const QString &gamesRoot, const QString &cacheDirectory, const ArtSources &sources, QObject *parent)
    : QObject(parent), m_gamesRoot(gamesRoot), m_cache(cacheDirectory), m_sources(sources) {
    m_retry.setSingleShot(true);
    connect(&m_retry, &QTimer::timeout, this, [this] {
        const QList<Job> jobs = m_later.values();
        m_later.clear();
        for (auto job : jobs) {
            job.left = job.names;
            job.source = 0;
            job.searched = false;
            m_queue.enqueue(job);
        }
        pump();
    });
}

QString Artwork::cachePath(const QString &system, const QString &baseName) const {
    const QByteArray hash = QCryptographicHash::hash(baseName.toUtf8(), QCryptographicHash::Sha1).toHex();
    return m_cache + "/" + system + "/" + QString::fromLatin1(hash) + ".png";
}

QString Artwork::missPath(const QString &system, const QString &baseName) const {
    return cachePath(system, baseName) + ".none";
}

QString Artwork::catalogPath(const QString &system) const {
    return QDir::cleanPath(m_cache + "/../catalogs/" + system + ".txt");
}

QString Artwork::cached(const QString &system, const QString &baseName) const {
    for (const char *suffix : {".png", ".jpg", ".jpeg", ".webp"}) {
        const QString own = m_gamesRoot + "/art/" + system + "/" + baseName + QLatin1String(suffix);
        if (QFileInfo::exists(own))
            return own;
    }
    const QString path = cachePath(system, baseName);
    return QFileInfo::exists(path) ? path : QString();
}

bool Artwork::knownMissing(const QString &system, const QString &baseName) const {
    const QFileInfo miss(missPath(system, baseName));
    return miss.exists() && miss.lastModified().secsTo(QDateTime::currentDateTime()) < MissRetrySeconds;
}

void Artwork::request(const QString &key, const QString &system, const QString &baseName) {
    if (knownMissing(system, baseName) || !Library::systemById(system) || m_later.contains(key))
        return;
    Job job{key, system, baseName, Library::thumbnailCandidates(baseName), {}, 0, false};
    job.left = job.names;
    m_queue.enqueue(job);
    pump();
}

void Artwork::pump() {
    while (m_active < MaxConcurrent && !m_queue.isEmpty()) {
        ++m_active;
        fetch(m_queue.dequeue());
    }
}

QNetworkRequest Artwork::requestFor(const QUrl &url, int timeoutMs) const {
    QNetworkRequest request{url};
    request.setHeader(QNetworkRequest::UserAgentHeader, "nook/" + QCoreApplication::applicationVersion());
    request.setTransferTimeout(timeoutMs);
    return request;
}

QUrl Artwork::pictureUrl(const Job &job, const QString &name) const {
    const QString file = QString::fromLatin1(QUrl::toPercentEncoding(name)) + ".png";
    if (job.source == 0)
        return QUrl(m_sources.gitHubFiles + "/" + Library::thumbnailRepo(job.system) + "/master/Named_Boxarts/" + file);
    return QUrl(m_sources.libretro + "/" + QString::fromLatin1(QUrl::toPercentEncoding(Library::systemById(job.system)->thumbnailSystem))
                + "/Named_Boxarts/" + file);
}

void Artwork::fetch(Job job) {
    const QString name = job.left.takeFirst();
    QNetworkReply *reply = m_network.get(requestFor(pictureUrl(job, name), 15000));
    connect(reply, &QNetworkReply::finished, this, [this, reply, job] {
        reply->deleteLater();
        const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        const QByteArray body = reply->error() == QNetworkReply::NoError && reply->bytesAvailable() <= MaxImageBytes
                                    ? reply->readAll() : QByteArray();
        // A picture must really decode before it's trusted, since it's about
        // to be drawn on screen.
        if (!body.isEmpty() && !QImage::fromData(body).isNull()) {
            const QString target = cachePath(job.system, job.baseName);
            QDir().mkpath(QFileInfo(target).absolutePath());
            QSaveFile file(target);
            if (file.open(QIODevice::WriteOnly) && file.write(body) == body.size() && file.commit()) {
                emit ready(job.key, target);
                after(job, Outcome::Picture);
                return;
            }
        }
        after(job, status == 404 ? Outcome::NotThere : Outcome::NoAnswer);
    });
}

void Artwork::after(Job job, Outcome outcome) {
    switch (nextStep(outcome, !job.left.isEmpty(), job.source == 0, job.searched)) {
    case Step::Done:
        m_retries = 0;
        --m_active;
        break;
    case Step::NextName:
        fetch(job);
        return;
    case Step::NextSource:
        job.source = 1;
        job.left = job.names;
        fetch(job);
        return;
    case Step::Search:
        job.searched = true;
        --m_active;
        search(job);
        break;
    case Step::Later:
        --m_active;
        later(job);
        break;
    }
    pump();
}

void Artwork::search(Job job) {
    if (m_catalogs.contains(job.system)) {
        const QString match = closestBoxart(job.baseName, m_catalogs.value(job.system));
        if (match.isEmpty()) {
            remember(job);
            return;
        }
        job.names = {match};
        job.left = job.names;
        job.source = 0;
        m_queue.prepend(job);
        return;
    }
    const bool alreadyAsked = m_waiting.contains(job.system);
    m_waiting[job.system] << job;
    if (!alreadyAsked)
        fetchCatalog(job.system);
}

void Artwork::fetchCatalog(const QString &system) {
    QFile saved(catalogPath(system));
    const QFileInfo info(saved);
    if (info.exists() && info.lastModified().secsTo(QDateTime::currentDateTime()) < CatalogFreshSeconds
        && saved.open(QIODevice::ReadOnly | QIODevice::Text)) {
        catalogArrived(system, QString::fromUtf8(saved.readAll()).split('\n', Qt::SkipEmptyParts));
        return;
    }
    fetchCatalogFromGitHub(system);
}

// Two small questions to GitHub: where the covers folder is, then what's in it.
void Artwork::fetchCatalogFromGitHub(const QString &system) {
    const QString repo = m_sources.gitHubApi + "/" + Library::thumbnailRepo(system);
    QNetworkReply *root = m_network.get(requestFor(QUrl(repo + "/git/trees/master"), 30000));
    connect(root, &QNetworkReply::finished, this, [this, root, repo, system] {
        root->deleteLater();
        const QString id = root->error() == QNetworkReply::NoError ? gitHubTreeId(root->readAll(), "Named_Boxarts") : QString();
        if (id.isEmpty()) {
            fetchCatalogFromLibretro(system, true);
            return;
        }
        QNetworkReply *folder = m_network.get(requestFor(QUrl(repo + "/git/trees/" + id), 30000));
        connect(folder, &QNetworkReply::finished, this, [this, folder, system] {
            folder->deleteLater();
            const QByteArray json = folder->error() == QNetworkReply::NoError ? folder->readAll() : QByteArray();
            // A list cut short by GitHub would look like art that isn't there.
            const bool whole = !json.isEmpty() && !QJsonDocument::fromJson(json).object().value("truncated").toBool();
            const QStringList names = whole ? parseGitHubTree(json) : QStringList();
            if (names.isEmpty())
                fetchCatalogFromLibretro(system, true);
            else
                catalogArrived(system, names);
        });
    });
}

void Artwork::fetchCatalogFromLibretro(const QString &system, bool) {
    const QUrl url(m_sources.libretro + "/" + QString::fromLatin1(QUrl::toPercentEncoding(Library::systemById(system)->thumbnailSystem))
                   + "/Named_Boxarts/");
    QNetworkReply *reply = m_network.get(requestFor(url, 30000));
    connect(reply, &QNetworkReply::finished, this, [this, reply, system] {
        reply->deleteLater();
        const QStringList names = reply->error() == QNetworkReply::NoError ? parseCatalog(reply->readAll()) : QStringList();
        if (names.isEmpty())
            catalogMissing(system);
        else
            catalogArrived(system, names);
    });
}

void Artwork::catalogArrived(const QString &system, const QStringList &names) {
    // A new list may hold covers that weren't there before: anything marked
    // missing for this system gets another look.
    const QString path = catalogPath(system);
    QFile old(path);
    const QStringList before = old.open(QIODevice::ReadOnly | QIODevice::Text)
                                   ? QString::fromUtf8(old.readAll()).split('\n', Qt::SkipEmptyParts) : QStringList();
    old.close();
    if (before != names) {
        QDir().mkpath(QFileInfo(path).absolutePath());
        QSaveFile file(path);
        if (file.open(QIODevice::WriteOnly | QIODevice::Text)) {
            file.write(names.join('\n').toUtf8() + '\n');
            file.commit();
        }
        const auto misses = QDir(m_cache + "/" + system).entryInfoList({"*.none"}, QDir::Files);
        for (const auto &miss : misses)
            QFile::remove(miss.absoluteFilePath());
    } else {
        // Still the same list: it's fresh again for another week.
        QFile(path).setFileTime(QDateTime::currentDateTime(), QFileDevice::FileModificationTime);
    }
    m_catalogs.insert(system, names);
    for (const auto &job : m_waiting.take(system))
        search(job);
    pump();
}

void Artwork::catalogMissing(const QString &system) {
    // No fresh list from anywhere: an old one is still better than none.
    QFile saved(catalogPath(system));
    if (saved.open(QIODevice::ReadOnly | QIODevice::Text)) {
        const QStringList names = QString::fromUtf8(saved.readAll()).split('\n', Qt::SkipEmptyParts);
        if (!names.isEmpty()) {
            m_catalogs.insert(system, names);
            for (const auto &job : m_waiting.take(system))
                search(job);
            pump();
            return;
        }
    }
    for (const auto &job : m_waiting.take(system))
        later(job);
}

// Only the list saying so makes art missing.
void Artwork::remember(const Job &job) {
    const QString miss = missPath(job.system, job.baseName);
    QDir().mkpath(QFileInfo(miss).absolutePath());
    QFile marker(miss);
    if (marker.open(QIODevice::WriteOnly))
        marker.close();
}

void Artwork::later(const Job &job) {
    m_later.insert(job.key, job);
    retryLater();
}

void Artwork::retryLater() {
    if (m_retry.isActive())
        return;
    const int minutes = RetryMinutes[std::min<int>(m_retries, std::size(RetryMinutes) - 1)];
    ++m_retries;
    m_retry.start(minutes * 60 * 1000);
}
