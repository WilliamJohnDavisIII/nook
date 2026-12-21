#include "season.h"

#include <algorithm>
#include <cmath>

namespace {
// 0 before from, 1 after to, and an even climb between.
double climb(double hour, double from, double to) {
    const double t = std::clamp((hour - from) / (to - from), 0.0, 1.0);
    return t * t * (3 - 2 * t);
}

double hours(const QTime &time) {
    return time.hour() + time.minute() / 60.0;
}
}

Season::Season(const QDateTime &fixed, QObject *parent)
    : QObject(parent), m_now(fixed.isValid() ? fixed : QDateTime::currentDateTime()) {
    if (fixed.isValid())
        return;
    // The light moves slowly, and a minute late to midnight is soon enough.
    m_timer.setInterval(60000);
    connect(&m_timer, &QTimer::timeout, this, [this] {
        m_now = QDateTime::currentDateTime();
        emit changed();
    });
    m_timer.start();
}

QString Season::dayOf(const QDate &date) {
    if ((date.month() == 12 && date.day() == 31) || (date.month() == 1 && date.day() == 1))
        return "fireworks";
    if (date.month() == 12)
        return "lights";
    if (date.month() == 10 && date.day() == 31)
        return "halloween";
    return {};
}

QString Season::greeting() const {
    const QDate date = m_now.date();
    if (date.month() == 1 && date.day() == 1)
        return tr("Happy New Year");
    if (date.month() == 12 && date.day() == 31)
        return tr("New Year's Eve");
    if (date.month() == 12 && date.day() == 24)
        return tr("Christmas Eve");
    if (date.month() == 12 && date.day() == 25)
        return tr("Merry Christmas");
    if (date.month() == 10 && date.day() == 31)
        return tr("Happy Halloween");
    return {};
}

double Season::warmthAt(const QTime &time) {
    const double hour = hours(time);
    const double dawn = climb(hour, 5, 6.75) * (1 - climb(hour, 7, 9.5));
    const double dusk = climb(hour, 16, 18.5) * (1 - climb(hour, 19, 21));
    return std::max(dawn, dusk);
}

double Season::nightAt(const QTime &time) {
    const double hour = hours(time);
    return std::max(climb(hour, 19, 22), 1 - climb(hour, 4.5, 7));
}
