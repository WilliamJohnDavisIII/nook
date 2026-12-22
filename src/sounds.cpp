#include "sounds.h"

#include <QAudioDevice>
#include <QAudioSink>
#include <QFile>
#include <QMediaDevices>
#include <QMutexLocker>
#include <QtEndian>
#include <algorithm>
#include <cstring>

void SoundMixer::add(const QList<qint16> *clip, bool loop) {
    if (!clip || clip->isEmpty())
        return;
    QMutexLocker locker(&m_lock);
    if (m_voices.size() < MaxVoices)
        m_voices.append({clip, 0, loop});
}

void SoundMixer::release(const QList<qint16> *clip) {
    QMutexLocker locker(&m_lock);
    for (auto &voice : m_voices)
        if (voice.clip == clip && voice.loop && voice.fading < 0)
            voice.fading = FadeSamples;
}

void SoundMixer::mix(qint16 *out, qint64 frames) {
    std::fill(out, out + frames, qint16(0));
    QMutexLocker locker(&m_lock);
    for (auto &voice : m_voices) {
        const qint16 *samples = voice.clip->constData();
        const qint64 length = voice.clip->size();
        for (qint64 i = 0; i < frames && voice.at < length; ++i) {
            int sample = samples[voice.at];
            if (voice.fading >= 0) {
                sample = sample * voice.fading / FadeSamples;
                if (voice.fading-- == 0) {
                    voice.at = length;
                    break;
                }
            }
            out[i] = qint16(std::clamp(int(out[i]) + sample, -32768, 32767));
            if (++voice.at == length && voice.loop)
                voice.at = 0;
        }
    }
    m_voices.removeIf([](const Voice &voice) { return voice.at >= voice.clip->size(); });
}

bool SoundMixer::ringing() const {
    QMutexLocker locker(&m_lock);
    return !m_voices.isEmpty();
}

// What the sound card reads from: always as much as it asks for.
class Sounds::Stream : public QIODevice {
public:
    explicit Stream(SoundMixer *mixer) : m_mixer(mixer) { open(QIODevice::ReadOnly | QIODevice::Unbuffered); }
    bool isSequential() const override { return true; }
    qint64 bytesAvailable() const override { return 1 << 20; }

protected:
    qint64 readData(char *data, qint64 size) override {
        const qint64 frames = size / qint64(sizeof(qint16));
        m_mixer->mix(reinterpret_cast<qint16 *>(data), frames);
        return frames * qint64(sizeof(qint16));
    }
    qint64 writeData(const char *, qint64) override { return -1; }

private:
    SoundMixer *m_mixer;
};

QList<qint16> Sounds::readWav(const QByteArray &file, int *rate) {
    if (file.size() < 12 || !file.startsWith("RIFF") || file.mid(8, 4) != "WAVE")
        return {};
    const auto *bytes = reinterpret_cast<const uchar *>(file.constData());
    bool plain = false;
    qsizetype at = 12;
    while (at + 8 <= file.size()) {
        const QByteArray tag = file.mid(at, 4);
        const quint32 length = qFromLittleEndian<quint32>(bytes + at + 4);
        const qsizetype body = at + 8;
        if (body + qsizetype(length) > file.size())
            return {};
        if (tag == "fmt " && length >= 16) {
            // PCM, one channel, 16 bits: what bin/make-sounds writes.
            plain = qFromLittleEndian<quint16>(bytes + body) == 1 && qFromLittleEndian<quint16>(bytes + body + 2) == 1
                    && qFromLittleEndian<quint16>(bytes + body + 14) == 16;
            if (rate)
                *rate = int(qFromLittleEndian<quint32>(bytes + body + 4));
        } else if (tag == "data") {
            if (!plain)
                return {};
            QList<qint16> samples(length / 2);
            for (qsizetype i = 0; i < samples.size(); ++i)
                samples[i] = qFromLittleEndian<qint16>(bytes + body + i * 2);
            return samples;
        }
        at = body + length + (length & 1);
    }
    return {};
}

Sounds::Sounds(QObject *parent) : QObject(parent), m_stream(std::make_unique<Stream>(&m_mixer)) {
    int rate = 44100;
    for (const QString name : {"move", "shelf", "lift", "flip", "slide", "insert", "blow",
                               "pick", "tear1", "tear2", "tear3", "strip", "crumple",
                               "lidopen", "lidshut", "spindle", "spinup", "scrape", "click", "switch", "tray", "pull"}) {
        QFile file(":/sounds/" + name + ".wav");
        if (file.open(QIODevice::ReadOnly))
            m_clips.insert(name, readWav(file.readAll(), &rate));
    }
    m_format.setSampleRate(rate);
    m_format.setChannelCount(1);
    m_format.setSampleFormat(QAudioFormat::Int16);

    // Checked a few times a second while something's open; closes the stream
    // once the last ring and the card's own buffer have run out.
    m_idle.setInterval(250);
    connect(&m_idle, &QTimer::timeout, this, &Sounds::quietDown);
}

Sounds::~Sounds() {
    if (m_sink)
        m_sink->stop();
}

void Sounds::release(const QString &name) {
    const auto clip = m_clips.constFind(name);
    if (clip != m_clips.constEnd())
        m_mixer.release(&*clip);
}

void Sounds::start(const QString &name, bool loop) {
    const auto clip = m_clips.constFind(name);
    if (clip == m_clips.constEnd() || clip->isEmpty())
        return;
    if (!m_sink) {
        // Opened fresh each time, so it follows whatever the sound goes to now.
        const QAudioDevice device = QMediaDevices::defaultAudioOutput();
        if (device.isNull())
            return;
        m_sink = std::make_unique<QAudioSink>(device, m_format);
        // Short, so the ring lands with the move and not after it.
        m_sink->setBufferSize(m_format.bytesForDuration(40000));
        m_mixer.add(&*clip, loop);
        m_sink->start(m_stream.get());
    } else {
        m_mixer.add(&*clip, loop);
    }
    m_quietTicks = 0;
    m_idle.start();
}

void Sounds::quietDown() {
    if (m_mixer.ringing()) {
        m_quietTicks = 0;
        return;
    }
    if (++m_quietTicks < 3)
        return;
    m_idle.stop();
    if (m_sink) {
        m_sink->stop();
        m_sink.reset();
    }
}
