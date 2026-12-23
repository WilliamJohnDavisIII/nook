#pragma once

#include "filmsheet.h"

#include <QQuickItem>
#include <QSizeF>
#include <QVector4D>

// Draws the wrap while it's being pulled off a box, over the box GameCard draws and
// with the same perspective.
class WrapFilm : public QQuickItem {
    Q_OBJECT
    // The box: how big it is, where its near corner stands, how far it's turned and
    // how far away the eye is, all in this item's own pixels.
    Q_PROPERTY(QSizeF box MEMBER m_box NOTIFY boxChanged)
    Q_PROPERTY(qreal depth MEMBER m_depth NOTIFY boxChanged)
    Q_PROPERTY(qreal cornerX MEMBER m_cornerX NOTIFY boxChanged)
    Q_PROPERTY(qreal floorY MEMBER m_floorY NOTIFY boxChanged)
    Q_PROPERTY(qreal angle MEMBER m_angle NOTIFY boxChanged)
    Q_PROPERTY(qreal eye MEMBER m_eye NOTIFY boxChanged)
    Q_PROPERTY(bool cardboard MEMBER m_cardboard NOTIFY boxChanged)
    Q_PROPERTY(qreal seed MEMBER m_seed NOTIFY boxChanged)
    // The room's light on it: red, green and blue.
    Q_PROPERTY(QVector4D lit MEMBER m_lit NOTIFY boxChanged)

    Q_PROPERTY(bool on READ on NOTIFY onChanged)
    Q_PROPERTY(qreal progress READ progress NOTIFY progressChanged)

public:
    explicit WrapFilm(QQuickItem *parent = nullptr);

    bool on() const { return m_on; }
    qreal progress() const { return m_sheet.progress(); }

    // Takes over from the still film, with a corner already lifted.
    Q_INVOKABLE void begin();
    // Gone without a trace.
    Q_INVOKABLE void clear();
    // Which way it's being pulled, -1 to 1 each way, right and down positive.
    Q_INVOKABLE void pull(qreal x, qreal y) { m_sheet.pull(float(x), float(-y)); }
    // How far a mouse has dragged it, in pixels.
    Q_INVOKABLE void drag(qreal x, qreal y);
    Q_INVOKABLE void finish() { m_sheet.finish(); }
    Q_INVOKABLE void advance(qreal seconds);

signals:
    void boxChanged();
    void onChanged();
    void progressChanged();
    // Some of it gave, from 0 to 1.
    void tore(qreal amount);
    void stripDone();
    // All of it is off the box, and falling.
    void cameOff();
    void finished();

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;

private:
    FilmSheet m_sheet;
    QSizeF m_box;
    QVector4D m_lit{1, 1, 1, 1};
    qreal m_depth = 0, m_cornerX = 0, m_floorY = 0, m_angle = 0, m_eye = 1, m_seed = 0;
    bool m_cardboard = true, m_on = false;
};
