#pragma once

#include <QDateTime>
#include <QObject>
#include <QTimer>

// What the time of day and the time of year do to the room. The rules are plain
// functions of a date, so they can be checked without waiting for December.
class Season : public QObject {
    Q_OBJECT
    // lights, fireworks, halloween, or nothing on an ordinary day.
    Q_PROPERTY(QString day READ day NOTIFY changed)
    Q_PROPERTY(QString greeting READ greeting NOTIFY changed)
    // How low the sun is, 0 to 1: highest at dawn and at dusk.
    Q_PROPERTY(double warmth READ warmth NOTIFY changed)
    // How dark it is outside, 0 to 1.
    Q_PROPERTY(double night READ night NOTIFY changed)

public:
    // Always this moment, if one is given. NOOK_DATE sets it, to see a day early.
    explicit Season(const QDateTime &fixed = {}, QObject *parent = nullptr);

    QString day() const { return dayOf(m_now.date()); }
    QString greeting() const;
    double warmth() const { return warmthAt(m_now.time()); }
    double night() const { return nightAt(m_now.time()); }

    static QString dayOf(const QDate &date);
    static double warmthAt(const QTime &time);
    static double nightAt(const QTime &time);

signals:
    void changed();

private:
    QDateTime m_now;
    QTimer m_timer;
};
