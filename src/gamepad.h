#pragma once

#include <QList>
#include <QObject>
#include <QPointF>
#include <QStringList>
#include <QTimer>

struct InputFrame {
    bool left = false, right = false, up = false, down = false;
    bool south = false, east = false, north = false, west = false;
    bool shoulderLeft = false, shoulderRight = false;
    bool select = false, start = false;
    // The right stick, pushed in.
    bool stick = false;
};

// Which way the stick points, if any: one way at a time, so a push that's a
// little off doesn't change shelf in the middle of a row. It takes a firm push to
// start and a clear release to stop, so it can't flicker at the edge.
struct StickDirection {
    int x = 0, y = 0;
    static StickDirection from(int stickX, int stickY, StickDirection was);
};

// Turns raw button states into the drawer's actions. Kept apart from SDL so
// repeat timing and the exit combo can be tested without a controller.
class InputInterpreter {
public:
    QStringList update(const InputFrame &frame, qint64 nowMs, bool gameRunning);

private:
    // A direction being held: it goes once, waits, then repeats.
    struct Held {
        int direction = 0;
        qint64 next = 0;
        int repeats = 0;
    };
    struct Pace {
        qint64 delay, rate, fastRate;
        int fastAfter;
    };
    void edge(bool now, bool &was, const char *action, QStringList &out);
    static void hold(Held &held, int direction, qint64 nowMs, const Pace &pace, const char *back, const char *forth,
                     QStringList &out);

    InputFrame m_was;
    Held m_along, m_between;
    // Confirm went down here, so letting it go matters here too.
    bool m_playDown = false;
    qint64 m_comboStarted = -1;
    bool m_comboFired = false;
    bool m_wasRunning = false;
};

// The controller, through SDL. While a game runs it watches for nothing but
// the exit combo, which works the same in every emulator.
class Gamepad : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool connected READ connected NOTIFY connectedChanged)
    Q_PROPERTY(QString name READ name NOTIFY connectedChanged)
    Q_PROPERTY(bool gameRunning READ gameRunning WRITE setGameRunning NOTIFY gameRunningChanged)
    Q_PROPERTY(bool nintendoLayout READ nintendoLayout NOTIFY connectedChanged)
    // Whether the pad was the last thing touched, so the hints can show the
    // buttons for whatever is in your hands.
    Q_PROPERTY(bool inUse READ inUse NOTIFY inUseChanged)
    // Which way the stick, the D-pad or the arrow keys lean and how far: 1 at most,
    // right and down positive. For pulling at something rather than stepping along.
    Q_PROPERTY(QPointF lean READ lean NOTIFY leanChanged)

public:
    explicit Gamepad(QObject *parent = nullptr);
    ~Gamepad() override;

    bool connected() const { return !m_pads.isEmpty(); }
    QString name() const { return m_name; }
    // SDL's own name for the pad, which is how other SDL programs (Dolphin) know it.
    QString sdlName() const { return m_sdlName; }
    bool gameRunning() const { return m_gameRunning; }
    void setGameRunning(bool running);
    bool nintendoLayout() const { return m_nintendoLayout; }
    bool inUse() const { return m_inUse && connected(); }
    void setRumbleEnabled(bool enabled) { m_rumbleEnabled = enabled; }
    // A short shake: strengths from 0 to 1, the deep motor and the light one.
    // Never while a game has the pad.
    Q_INVOKABLE void rumble(double deep, double light, int ms);
    Q_INVOKABLE void stopRumble();

    QPointF lean() const { return m_lean; }
    // A stick at rest is never quite at rest, so its middle counts as nothing.
    static QPointF leanFrom(int stickX, int stickY);

    bool eventFilter(QObject *watched, QEvent *event) override;

    // 8BitDo pads are labelled like a Super Nintendo's: A on the right, B at the
    // bottom. Even in Xbox mode that holds, so "confirm" belongs on the right.
    static bool usesNintendoLayout(const QString &deviceName);

signals:
    void action(const QString &name);
    // Confirm let go, on the pad or the keyboard.
    void confirmReleased();
    void inUseChanged();
    void leanChanged();
    void connectedChanged();
    void gameRunningChanged();

private:
    void poll();
    void refreshPads();
    void setInUse(bool inUse);
    void updateLean();

    QList<void *> m_pads;
    QString m_name;
    QString m_sdlName;
    bool m_available = false;
    bool m_nintendoLayout = false;
    bool m_gameRunning = false;
    bool m_inUse = true;
    bool m_rumbleEnabled = true;
    StickDirection m_stick;
    QPointF m_lean, m_padLean;
    // Arrow keys down: left, right, up, down.
    bool m_arrows[4] = {};
    QTimer m_timer;
    InputInterpreter m_interpreter;
};
