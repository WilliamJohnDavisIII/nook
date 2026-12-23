#include "gamepad.h"

#include <QDateTime>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QKeyEvent>
#include <SDL3/SDL.h>
#include <algorithm>
#include <cstdlib>
#include <limits>

namespace {
constexpr qint64 ExitHoldMs = 1000;
constexpr int StickPush = 18000;
constexpr int StickRelease = 11000;
}

StickDirection StickDirection::from(int stickX, int stickY, StickDirection was) {
    const auto pointed = [](int value, int before) {
        const int threshold = before != 0 && (value > 0) == (before > 0) ? StickRelease : StickPush;
        return value > threshold ? 1 : value < -threshold ? -1 : 0;
    };
    StickDirection now{pointed(stickX, was.x), pointed(stickY, was.y)};
    if (now.x != 0 && now.y != 0) {
        if (std::abs(stickX) >= std::abs(stickY))
            now.y = 0;
        else
            now.x = 0;
    }
    return now;
}

void InputInterpreter::hold(Held &held, int direction, qint64 nowMs, const Pace &pace, const char *back,
                            const char *forth, QStringList &out) {
    if (direction != held.direction) {
        held = {direction, nowMs + pace.delay, 0};
        if (direction != 0)
            out << QLatin1String(direction < 0 ? back : forth);
    } else if (direction != 0 && nowMs >= held.next) {
        out << QLatin1String(direction < 0 ? back : forth);
        ++held.repeats;
        held.next = nowMs + (held.repeats >= pace.fastAfter ? pace.fastRate : pace.rate);
    }
}

void InputInterpreter::edge(bool now, bool &was, const char *action, QStringList &out) {
    if (now && !was)
        out << QLatin1String(action);
    was = now;
}

QStringList InputInterpreter::update(const InputFrame &frame, qint64 nowMs, bool gameRunning) {
    QStringList actions;

    // Buttons still held from the moment a game ended mustn't act on the
    // drawer, so the first frame after a game only records what's down.
    if (m_wasRunning && !gameRunning) {
        m_was = frame;
        // A direction still held waits to be let go before it counts again.
        m_along = {frame.left == frame.right ? 0 : frame.left ? -1 : 1, std::numeric_limits<qint64>::max(), 0};
        m_between = {frame.up == frame.down ? 0 : frame.up ? -1 : 1, std::numeric_limits<qint64>::max(), 0};
        m_playDown = false;
        m_comboStarted = -1;
        m_comboFired = false;
        m_wasRunning = false;
        return actions;
    }
    m_wasRunning = gameRunning;

    if (gameRunning) {
        m_playDown = false;
        // Held, not tapped: PS1 and PS2 games use Select and Start themselves.
        if (frame.select && frame.start) {
            if (m_comboStarted < 0)
                m_comboStarted = nowMs;
            if (!m_comboFired && nowMs - m_comboStarted >= ExitHoldMs) {
                actions << "exitGame";
                m_comboFired = true;
            }
        } else {
            m_comboStarted = -1;
            m_comboFired = false;
        }
        m_was = frame;
        return actions;
    }

    // Along a shelf it picks up speed. Between shelves it keeps an even pace,
    // about as fast as one shelf can follow another.
    hold(m_along, frame.left == frame.right ? 0 : frame.left ? -1 : 1, nowMs, {380, 140, 75, 7}, "left", "right",
         actions);
    hold(m_between, frame.up == frame.down ? 0 : frame.up ? -1 : 1, nowMs, {420, 300, 300, 1}, "shelfUp",
         "shelfDown", actions);
    edge(frame.shoulderLeft, m_was.shoulderLeft, "familyPrevious", actions);
    edge(frame.shoulderRight, m_was.shoulderRight, "familyNext", actions);
    if (frame.south && !m_was.south)
        m_playDown = true;
    edge(frame.south, m_was.south, "play", actions);
    if (!frame.south && m_playDown) {
        m_playDown = false;
        actions << "playReleased";
    }
    edge(frame.east, m_was.east, "back", actions);
    edge(frame.north, m_was.north, "music", actions);
    edge(frame.west, m_was.west, "pickUp", actions);
    edge(frame.start, m_was.start, "help", actions);
    edge(frame.select, m_was.select, "search", actions);
    edge(frame.stick, m_was.stick, "lamp", actions);
    m_was = frame;
    return actions;
}

// SDL renames pads after whatever they imitate, so an 8BitDo in Xbox mode reaches
// us as an "Xbox One S Controller". The kernel still has the name it reported.
static QString deviceName(void *handle) {
    auto *pad = static_cast<SDL_Gamepad *>(handle);
    if (const char *path = SDL_GetGamepadPath(pad)) {
        QFile file(QStringLiteral("/sys/class/input/%1/device/name").arg(QFileInfo(QString::fromUtf8(path)).fileName()));
        if (file.open(QIODevice::ReadOnly)) {
            const QString name = QString::fromUtf8(file.readAll()).trimmed();
            if (!name.isEmpty())
                return name;
        }
    }
    return QString::fromUtf8(SDL_GetGamepadName(pad));
}

bool Gamepad::usesNintendoLayout(const QString &deviceName) {
    return deviceName.contains("8bitdo", Qt::CaseInsensitive);
}

Gamepad::Gamepad(QObject *parent) : QObject(parent) {
    // HIDAPI would open the controller directly and can fight the emulator for
    // it. The plain evdev route lets both read the same pad side by side.
    SDL_SetHint(SDL_HINT_JOYSTICK_HIDAPI, "0");
    SDL_SetHint(SDL_HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS, "1");
    // Qt owns the process's signals and windows; SDL is only here for input.
    SDL_SetHint(SDL_HINT_NO_SIGNAL_HANDLERS, "1");

    m_available = SDL_Init(SDL_INIT_GAMEPAD);
    if (!m_available) {
        qWarning("Controller support is off: %s", SDL_GetError());
        return;
    }
    refreshPads();
    connect(&m_timer, &QTimer::timeout, this, &Gamepad::poll);
    m_timer.start(16);
}

Gamepad::~Gamepad() {
    for (void *pad : std::as_const(m_pads))
        SDL_CloseGamepad(static_cast<SDL_Gamepad *>(pad));
    if (m_available)
        SDL_Quit();
}

void Gamepad::setGameRunning(bool running) {
    if (running == m_gameRunning)
        return;
    if (running)
        stopRumble();
    m_gameRunning = running;
    emit gameRunningChanged();
}

void Gamepad::rumble(double deep, double light, int ms) {
    if (!m_rumbleEnabled || m_gameRunning || !inUse())
        return;
    const auto strength = [](double value) { return Uint16(std::clamp(value, 0.0, 1.0) * 65535); };
    // Pads without motors say no, which is fine.
    for (void *pad : std::as_const(m_pads))
        SDL_RumbleGamepad(static_cast<SDL_Gamepad *>(pad), strength(deep), strength(light), Uint32(std::max(0, ms)));
}

void Gamepad::stopRumble() {
    for (void *pad : std::as_const(m_pads))
        SDL_RumbleGamepad(static_cast<SDL_Gamepad *>(pad), 0, 0, 0);
}

void Gamepad::setInUse(bool inUse) {
    if (inUse == m_inUse)
        return;
    m_inUse = inUse;
    emit inUseChanged();
}

// Watches the whole app for the keyboard. Shortcuts swallow a key going down but
// say nothing of it coming up, and holding confirm needs both.
bool Gamepad::eventFilter(QObject *, QEvent *event) {
    if (event->type() == QEvent::ShortcutOverride || event->type() == QEvent::KeyPress || event->type() == QEvent::KeyRelease) {
        const int key = static_cast<QKeyEvent *>(event)->key();
        const int arrow = key == Qt::Key_Left ? 0 : key == Qt::Key_Right ? 1 : key == Qt::Key_Up ? 2 : key == Qt::Key_Down ? 3 : -1;
        if (arrow >= 0 && !(event->type() == QEvent::KeyRelease && static_cast<QKeyEvent *>(event)->isAutoRepeat())) {
            m_arrows[arrow] = event->type() != QEvent::KeyRelease;
            updateLean();
        }
    } else if (event->type() == QEvent::ApplicationDeactivate) {
        // Whatever comes up now, comes up somewhere else.
        std::fill(std::begin(m_arrows), std::end(m_arrows), false);
        updateLean();
    }
    if (event->type() == QEvent::KeyPress || event->type() == QEvent::ShortcutOverride
        || event->type() == QEvent::MouseButtonPress) {
        setInUse(false);
    } else if (event->type() == QEvent::KeyRelease) {
        const auto *key = static_cast<QKeyEvent *>(event);
        if (!key->isAutoRepeat() && (key->key() == Qt::Key_Return || key->key() == Qt::Key_Enter || key->key() == Qt::Key_Space))
            emit confirmReleased();
    }
    return false;
}

QPointF Gamepad::leanFrom(int stickX, int stickY) {
    constexpr double Rest = 0.2;
    const double x = std::clamp(stickX / 32767.0, -1.0, 1.0), y = std::clamp(stickY / 32767.0, -1.0, 1.0);
    const double far = std::hypot(x, y);
    if (far <= Rest)
        return {};
    // From nothing at the edge of the middle to all of it at the rim.
    const double strength = std::min(1.0, (far - Rest) / (0.95 - Rest));
    return {x / far * strength, y / far * strength};
}

void Gamepad::updateLean() {
    QPointF keys(m_arrows[1] - m_arrows[0], m_arrows[3] - m_arrows[2]);
    if (keys.x() != 0 && keys.y() != 0)
        keys *= M_SQRT1_2;
    const QPointF lean = keys.isNull() ? m_padLean : keys;
    if (lean == m_lean)
        return;
    m_lean = lean;
    emit leanChanged();
}

void Gamepad::refreshPads() {
    for (void *pad : std::as_const(m_pads))
        SDL_CloseGamepad(static_cast<SDL_Gamepad *>(pad));
    m_pads.clear();

    int count = 0;
    SDL_JoystickID *ids = SDL_GetGamepads(&count);
    for (int i = 0; ids && i < count; ++i)
        if (SDL_Gamepad *pad = SDL_OpenGamepad(ids[i]))
            m_pads << pad;
    SDL_free(ids);

    m_name = m_pads.isEmpty() ? QString() : deviceName(m_pads.first());
    m_sdlName = m_pads.isEmpty() ? QString()
                                 : QString::fromUtf8(SDL_GetGamepadName(static_cast<SDL_Gamepad *>(m_pads.first())));
    m_nintendoLayout = usesNintendoLayout(m_name);
    m_inUse = !m_pads.isEmpty();
    emit connectedChanged();
    emit inUseChanged();
}

void Gamepad::poll() {
    SDL_Event event;
    bool changed = false;
    while (SDL_PollEvent(&event))
        if (event.type == SDL_EVENT_GAMEPAD_ADDED || event.type == SDL_EVENT_GAMEPAD_REMOVED)
            changed = true;
    if (changed)
        refreshPads();

    // Asleep behind another window, the drawer shouldn't respond at all, and
    // it can check far less often to spare the battery.
    const bool active = qGuiApp->applicationState() == Qt::ApplicationActive;
    const int interval = m_gameRunning ? 33 : active ? 16 : 250;
    if (m_timer.interval() != interval)
        m_timer.setInterval(interval);

    InputFrame frame;
    int stickX = 0, stickY = 0;
    for (void *handle : std::as_const(m_pads)) {
        auto *pad = static_cast<SDL_Gamepad *>(handle);
        const auto button = [pad](SDL_GamepadButton which) { return SDL_GetGamepadButton(pad, which); };
        // With more than one pad, whichever stick is pushed furthest.
        const int x = SDL_GetGamepadAxis(pad, SDL_GAMEPAD_AXIS_LEFTX);
        const int y = SDL_GetGamepadAxis(pad, SDL_GAMEPAD_AXIS_LEFTY);
        if (std::max(std::abs(x), std::abs(y)) > std::max(std::abs(stickX), std::abs(stickY))) {
            stickX = x;
            stickY = y;
        }
        frame.left |= button(SDL_GAMEPAD_BUTTON_DPAD_LEFT);
        frame.right |= button(SDL_GAMEPAD_BUTTON_DPAD_RIGHT);
        frame.up |= button(SDL_GAMEPAD_BUTTON_DPAD_UP);
        frame.down |= button(SDL_GAMEPAD_BUTTON_DPAD_DOWN);
        frame.south |= button(m_nintendoLayout ? SDL_GAMEPAD_BUTTON_EAST : SDL_GAMEPAD_BUTTON_SOUTH);
        frame.east |= button(m_nintendoLayout ? SDL_GAMEPAD_BUTTON_SOUTH : SDL_GAMEPAD_BUTTON_EAST);
        frame.north |= button(SDL_GAMEPAD_BUTTON_NORTH);
        frame.west |= button(SDL_GAMEPAD_BUTTON_WEST);
        frame.shoulderLeft |= button(SDL_GAMEPAD_BUTTON_LEFT_SHOULDER);
        frame.shoulderRight |= button(SDL_GAMEPAD_BUTTON_RIGHT_SHOULDER);
        frame.select |= button(SDL_GAMEPAD_BUTTON_BACK);
        frame.start |= button(SDL_GAMEPAD_BUTTON_START);
        frame.stick |= button(SDL_GAMEPAD_BUTTON_RIGHT_STICK);
    }

    QPointF lean(frame.right - frame.left, frame.down - frame.up);
    if (lean.isNull())
        lean = leanFrom(stickX, stickY);
    else if (lean.x() != 0 && lean.y() != 0)
        lean *= M_SQRT1_2;
    m_padLean = active && !m_gameRunning ? lean : QPointF();
    updateLean();

    m_stick = StickDirection::from(stickX, stickY, m_stick);
    frame.left |= m_stick.x < 0;
    frame.right |= m_stick.x > 0;
    frame.up |= m_stick.y < 0;
    frame.down |= m_stick.y > 0;

    const auto actions = m_interpreter.update(frame, QDateTime::currentMSecsSinceEpoch(), m_gameRunning);
    if (!m_gameRunning && !active)
        return;
    if (!m_gameRunning && !actions.isEmpty())
        setInUse(true);
    for (const auto &name : actions) {
        if (name == QLatin1String("playReleased"))
            emit confirmReleased();
        else
            emit action(name);
    }
}
