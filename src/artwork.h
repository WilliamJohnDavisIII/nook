#pragma once

#include <QHash>
#include <QNetworkAccessManager>
#include <QObject>
#include <QQueue>
#include <QTimer>

class QNetworkRequest;

// Where libretro's thumbnails can be had.
struct ArtSources {
    QString gitHubFiles = "https://raw.githubusercontent.com/libretro-thumbnails";
    QString gitHubApi = "https://api.github.com/repos/libretro-thumbnails";
    QString libretro = "https://thumbnails.libretro.com";
};

// Box art for a game: a picture you put in ~/Games/art/<system>/ wins, then
// the local cache, then libretro's thumbnails: their GitHub copy first, then
// their own server. A game with no art keeps its drawn cover, so a missing
// picture never leaves a hole in the shelf. Art is only taken as missing when
// a list of what exists says so; a server that's down just means trying again.
class Artwork : public QObject {
    Q_OBJECT

public:
    explicit Artwork(const QString &gamesRoot, const QString &cacheDirectory, const ArtSources &sources = ArtSources(),
                     QObject *parent = nullptr);

    // A local picture if there is one, without touching the network.
    QString cached(const QString &system, const QString &baseName) const;
    // Whether the lists say there's no art for it (tried again after a week).
    bool knownMissing(const QString &system, const QString &baseName) const;
    void request(const QString &key, const QString &system, const QString &baseName);

    // When a file's name isn't one the server uses, this picks the cover it most
    // likely means from the server's own list, or nothing rather than a wrong game.
    static QString closestBoxart(const QString &baseName, const QStringList &catalog);
    static QStringList parseCatalog(const QByteArray &indexPage);
    // GitHub's listing of a folder: the cover names in it, or the id of one
    // folder in it by name.
    static QStringList parseGitHubTree(const QByteArray &json);
    static QString gitHubTreeId(const QByteArray &json, const QString &folder);

    // What one try at a picture came to, and what happens next. Kept apart from
    // the network so the rules can be checked on their own.
    enum class Outcome { Picture, NotThere, NoAnswer };
    enum class Step { Done, NextName, NextSource, Search, Later };
    static Step nextStep(Outcome outcome, bool namesLeft, bool sourcesLeft, bool searched);

signals:
    void ready(const QString &key, const QString &path);

private:
    struct Job {
        QString key, system, baseName;
        QStringList names, left;
        int source = 0;
        bool searched = false;
    };

    void pump();
    void fetch(Job job);
    void after(Job job, Outcome outcome);
    void search(Job job);
    void fetchCatalog(const QString &system);
    void fetchCatalogFromGitHub(const QString &system);
    void fetchCatalogFromLibretro(const QString &system, bool fromGitHubFailed);
    void catalogArrived(const QString &system, const QStringList &names);
    void catalogMissing(const QString &system);
    void remember(const Job &job);
    void later(const Job &job);
    void retryLater();
    QUrl pictureUrl(const Job &job, const QString &name) const;
    QNetworkRequest requestFor(const QUrl &url, int timeoutMs) const;
    QString cachePath(const QString &system, const QString &baseName) const;
    QString missPath(const QString &system, const QString &baseName) const;
    QString catalogPath(const QString &system) const;

    QString m_gamesRoot, m_cache;
    ArtSources m_sources;
    QNetworkAccessManager m_network;
    QQueue<Job> m_queue;
    QHash<QString, QStringList> m_catalogs;
    QHash<QString, QList<Job>> m_waiting;
    // Games that got no answer, to ask about again.
    QHash<QString, Job> m_later;
    QTimer m_retry;
    int m_retries = 0;
    int m_active = 0;
};
