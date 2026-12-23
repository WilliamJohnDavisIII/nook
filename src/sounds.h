#pragma once

#include <QAudioFormat>
#include <QHash>
#include <QIODevice>
#include <QList>
#include <QMutex>
#include <QObject>
#include <QTimer>
#include <memory>

class QAudioSink;
class QMediaDevices;

// Adds the sounds that are ringing into one stream. On its own so it can be
// checked without a sound card: the sound card's thread calls mix(), the
// drawer's calls add().
class SoundMixer {
public:
    static constexpr int MaxVoices = 8;
    static constexpr int FadeSamples = 9000;

    // Starts a clip from its beginning, on top of whatever is ringing. With
    // every voice taken, the new one is left out.
    // It can come up from nothing over that many samples.
    void add(const QList<qint16> *clip, bool loop = false, int rise = 0);
    // Lets a clip that's going round fade away over a moment.
    void release(const QList<qint16> *clip, int fade = FadeSamples);
    // Fills frames with the mix; silence once everything has rung out.
    void mix(qint16 *out, qint64 frames);
    bool ringing() const;
    void clear();

private:
    struct Voice {
        const QList<qint16> *clip;
        qint64 at;
        bool loop = false;
        // Samples left of its fade. -1 while it isn't fading.
        int fading = -1;
        int fade = 1;
        // Samples it has come up by, of how many.
        int risen = 0;
        int rise = 0;
    };
    mutable QMutex m_lock;
    QList<Voice> m_voices;
};

// The drawer's sounds: a soft ring between games, a deeper one between shelves,
// and the small noises of handling a box. Qt's own sound-effect player (6.12) sometimes tidies a finished
// sound away from the sound card's thread, which leaves the drawer spinning on
// a closed socket until it's killed. So Nook mixes its sounds itself and hands
// the sound card one plain stream, opened when something rings and closed when
// it's quiet again, which also lets the speakers sleep.
class Sounds : public QObject {
    Q_OBJECT

public:
    explicit Sounds(QObject *parent = nullptr);
    ~Sounds() override;

    Q_INVOKABLE void play(const QString &name) { start(name, false); }
    // Round and round until release().
    Q_INVOKABLE void hold(const QString &name) { start(name, true); }
    Q_INVOKABLE void release(const QString &name);
    // What's heard in the room itself, under everything else: "rain", or nothing.
    Q_INVOKABLE void setRoom(const QString &name);

    // The samples of a 16-bit mono WAV file, and its rate. Empty if it's
    // anything else.
    static QList<qint16> readWav(const QByteArray &file, int *rate = nullptr);

private:
    class Stream;
    void quietDown();
    void start(const QString &name, bool loop, int rise = 0);
    void followOutput();

    QHash<QString, QList<qint16>> m_clips;
    QAudioFormat m_format;
    SoundMixer m_mixer;
    std::unique_ptr<Stream> m_stream;
    std::unique_ptr<QAudioSink> m_sink;
    QTimer m_idle;
    int m_quietTicks = 0;
    QString m_room;
    QMediaDevices *m_devices = nullptr;
    QByteArray m_output;
};
