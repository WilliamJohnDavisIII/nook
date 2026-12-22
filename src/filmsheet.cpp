#include "filmsheet.h"

#include <QPointF>
#include <algorithm>
#include <cmath>

namespace {
constexpr float Step = 1.0f / 120.0f;
constexpr float Spacing = 1.0f / 42.0f;
constexpr float Gravity = 5.0f;
// Where a case's tear strip runs, from the top down.
constexpr float StripTop = 1 - 0.076f, StripBottom = 1 - 0.110f;

float mix(float a, float b, float t) { return a + (b - a) * t; }

std::vector<float> run(float from, float to, float spacing, int least = 1) {
    const int parts = std::max(least, int(std::lround(std::abs(to - from) / spacing)));
    std::vector<float> places;
    for (int i = 0; i <= parts; ++i)
        places.push_back(mix(from, to, float(i) / parts));
    return places;
}

void append(std::vector<float> &places, const std::vector<float> &more) {
    places.insert(places.end(), more.begin() + (places.empty() ? 0 : 1), more.end());
}
}

QVector3D FilmSheet::place(float u, float v, bool *hidden) const {
    const float over = std::max(v - 1, 0.0f), under = std::max(-v, 0.0f);
    const float y = std::clamp(v, 0.0f, 1.0f), in = over + under;
    const float clear = 0.002f;
    if (hidden)
        *hidden = in > 1e-4f || u < -m_depth - 1e-4f || u > m_aspect + 1e-4f;
    if (u < -m_depth)
        return {-u - m_depth, y, -m_depth - clear};
    if (u < 0)
        return {in - (in > 0 ? 0 : clear), y, u};
    if (u > m_aspect)
        return {m_aspect - in + clear, y, -(u - m_aspect)};
    return {u, y, clear - in};
}

int FilmSheet::addPiece(const std::vector<std::vector<QPointF>> &net) {
    Piece piece;
    piece.rows = int(net.size());
    piece.columns = int(net.front().size());
    piece.first = int(m_nodes.size());
    const float phase = chance() * 60;
    for (int r = 0; r < piece.rows; ++r)
        for (int c = 0; c < piece.columns; ++c) {
            Node node;
            node.u = float(net[r][c].x());
            node.v = float(net[r][c].y());
            node.at = node.before = place(node.u, node.v, &node.hidden);
            // Clings in patches, so it gives unevenly.
            node.cling = 0.5f + 0.5f * std::sin(node.u * 17 + phase) * std::sin(node.v * 14 - phase * 1.7f)
                         + 0.25f * (chance() - 0.5f);
            const float side = std::min(c, piece.columns - 1 - c) * Spacing;
            const float ends = r == 0 ? 0 : r == piece.rows - 1 ? 0
                : std::min(float(net[piece.rows - 1][c].y() - net[r][c].y()), float(net[r][c].y() - net[0][c].y()));
            node.edge = std::min(side, std::abs(ends));
            m_nodes.push_back(node);
        }
    const auto link = [this](int a, int b, float give, bool fold) {
        const float du = m_nodes[a].u - m_nodes[b].u, dv = m_nodes[a].v - m_nodes[b].v;
        m_links.push_back({a, b, std::sqrt(du * du + dv * dv), give, fold});
    };
    for (int r = 0; r < piece.rows; ++r)
        for (int c = 0; c < piece.columns; ++c) {
            const int at = piece.node(r, c);
            if (c + 1 < piece.columns)
                link(at, piece.node(r, c + 1), 1, false);
            if (r + 1 < piece.rows)
                link(at, piece.node(r + 1, c), 1, false);
            if (c + 1 < piece.columns && r + 1 < piece.rows) {
                link(at, piece.node(r + 1, c + 1), 0.55f, false);
                link(piece.node(r, c + 1), piece.node(r + 1, c), 0.55f, false);
            }
            if (c + 2 < piece.columns)
                link(at, piece.node(r, c + 2), 0.10f, true);
            if (r + 2 < piece.rows)
                link(at, piece.node(r + 2, c), 0.10f, true);
        }
    m_pieces.push_back(piece);
    return int(m_pieces.size()) - 1;
}

void FilmSheet::reset(Kind kind, float aspect, float depth, unsigned seed) {
    *this = FilmSheet();
    m_kind = kind;
    m_aspect = std::clamp(aspect, 0.3f, 3.0f);
    m_depth = std::clamp(depth, 0.03f, 0.6f);
    m_random.seed(seed);

    const float fold = std::min(m_depth * 0.8f, 0.12f), back = std::min(m_depth * 0.5f, 0.06f);
    std::vector<float> across;
    append(across, run(-m_depth - back, -m_depth, Spacing));
    append(across, run(-m_depth, 0, Spacing, 2));

    if (kind == Shrink) {
        // It splits from top to bottom, a little in from the far edge, wandering.
        const float a = chance() * 6, b = chance() * 6;
        const auto split = [&](float v) {
            return m_aspect * (0.90f + 0.045f * std::sin(v * 4.3f + a) + 0.018f * std::sin(v * 13 + b))
                   + 0.006f * std::sin(v * 47 + a * 3);
        };
        const std::vector<float> up = [&] {
            std::vector<float> rows;
            append(rows, run(-fold, 0, Spacing));
            append(rows, run(0, 1, Spacing));
            append(rows, run(1, 1 + fold, Spacing));
            return rows;
        }();
        const int main = std::max(4, int(std::lround(m_aspect * 0.9f / Spacing)));
        const int rest = std::max(2, int(std::lround(m_aspect * 0.1f / Spacing)));
        const std::vector<float> far = run(m_aspect, m_aspect + fold, Spacing);
        std::vector<std::vector<QPointF>> sheet, sliver;
        for (const float v : up) {
            const float cut = split(v);
            std::vector<QPointF> row, side;
            for (const float u : across)
                row.push_back({u, v});
            for (int i = 1; i <= main; ++i)
                row.push_back({cut * i / main, v});
            for (int i = 0; i <= rest; ++i)
                side.push_back({mix(cut, m_aspect, float(i) / rest), v});
            for (size_t i = 1; i < far.size(); ++i)
                side.push_back({far[i], v});
            sheet.push_back(row);
            sliver.push_back(side);
        }
        addPiece(sheet);
        addPiece(sliver);
        grab(0, split(1), 1.0f, 0.11f);
    } else {
        append(across, run(0, m_aspect, Spacing));
        append(across, run(m_aspect, m_aspect + fold, Spacing));
        const auto piece = [&](const std::vector<float> &up) {
            std::vector<std::vector<QPointF>> net;
            for (const float v : up) {
                std::vector<QPointF> row;
                for (const float u : across)
                    row.push_back({u, v});
                net.push_back(row);
            }
            return addPiece(net);
        };
        std::vector<float> sleeve;
        append(sleeve, run(-fold, 0, Spacing));
        append(sleeve, run(0, StripBottom, Spacing));
        piece(sleeve);
        std::vector<float> cap;
        append(cap, run(StripTop, 1, Spacing, 3));
        append(cap, run(1, 1 + fold, Spacing));
        piece(cap);
        piece(run(StripBottom, StripTop, Spacing, 2));
        grab(2, m_aspect, (StripTop + StripBottom) / 2, 0.045f);
    }
}

void FilmSheet::setLoose(int index) {
    Node &node = m_nodes[index];
    if (!node.stuck)
        return;
    node.stuck = false;
    node.before = node.at;
}

void FilmSheet::grab(int piece, float u, float v, float radius) {
    m_inHand = piece;
    m_handStart = place(u, v);
    m_hand = m_handStart;
    m_handSpeed = {};
    m_gripAge = 0;
    m_given = 0;
    m_holds = 0.05f;
    m_giving = false;
    m_eager = 0;
    m_dragTo = {};
    m_dragFrom = {};
    m_reach = 0;
    const Piece &held = m_pieces[piece];
    for (int i = held.first; i < held.first + held.rows * held.columns; ++i) {
        Node &node = m_nodes[i];
        const float away = std::hypot(node.u - u, node.v - v);
        if (!node.hidden)
            m_reach = std::max(m_reach, away);
        if (away < radius) {
            setLoose(i);
            node.held = true;
            node.grip = node.at - m_handStart;
        }
    }
}

void FilmSheet::letGoOfHand() {
    for (Node &node : m_nodes)
        node.held = false;
    m_inHand = -1;
}

void FilmSheet::release(int index, QVector3D push) {
    Piece &piece = m_pieces[index];
    piece.released = true;
    for (int i = piece.first; i < piece.first + piece.rows * piece.columns; ++i)
        if (m_nodes[i].stuck) {
            setLoose(i);
            // It was stretched tight, so it jumps a little as it goes.
            const QVector3D stray(chance() - 0.5f, chance() - 0.5f, chance());
            m_nodes[i].before = m_nodes[i].at - (push + stray * 0.5f) * Step;
        }
}

void FilmSheet::pull(float x, float y) {
    m_want = {x, y, 0};
    if (m_want.lengthSquared() > 1)
        m_want.normalize();
    m_dragging = false;
}

void FilmSheet::drag(float x, float y) {
    // Taken hold of again, it goes on from where it was left.
    if (!m_dragging)
        m_dragFrom = m_hand - m_handStart;
    m_dragTo = m_dragFrom + QVector3D(x, y, 0);
    m_dragging = true;
}

void FilmSheet::finish() {
    m_auto = true;
    m_dragging = false;
}

void FilmSheet::moveHand(float dt) {
    if (m_inHand < 0)
        return;
    m_gripAge += dt;
    const bool strip = m_kind == Case && m_inHand == 2;
    QVector3D aim;
    float pace = strip ? 2.4f : 1.9f;
    if (m_auto) {
        m_autoFor += dt;
        // A slow start while it takes the strain, then one long pull.
        const float eased = std::clamp(m_gripAge / (strip ? 0.22f : 0.42f), 0.0f, 1.0f);
        aim = strip ? QVector3D(-1, -0.05f, 0) : QVector3D(-0.93f, -0.16f - 0.5f * std::min(1.0f, m_gripAge), 0);
        aim.normalize();
        aim *= 0.10f + 0.90f * eased * eased;
        // As far as it has to go, in the time there is.
        pace = (strip ? m_reach * 2.4f / 0.62f : m_reach * 1.75f / (m_kind == Case ? 0.75f : 1.15f));
    } else if (m_dragging) {
        QVector3D to = m_handStart + m_dragTo - m_hand;
        to.setZ(0);
        aim = to * 9 / pace;
        if (aim.lengthSquared() > 4)
            aim = aim.normalized() * 2;
        // The edge of the screen isn't the end of the pull.
        if (m_dragTo.length() > 0.25f)
            m_eager += dt * 0.35f;
    } else {
        aim = m_want;
    }
    const float strength = aim.length();
    if (strength < 0.06f) {
        m_idle += dt;
        aim = {};
    } else {
        m_idle = 0;
        // Leaning on it always gets there in the end.
        m_eager += dt * 0.5f * std::min(1.0f, strength);
    }
    m_handSpeed += (aim * pace - m_handSpeed) * std::min(1.0f, dt * 13);
    m_hand += m_handSpeed * dt;
    QVector3D gone = m_hand - m_handStart;
    gone.setZ(0);
    const float limit = m_reach * 1.9f + 0.3f;
    if (gone.length() > limit) {
        gone *= limit / gone.length();
        m_hand = {m_handStart.x() + gone.x(), m_handStart.y() + gone.y(), m_hand.z()};
    }
    // It comes toward you as it goes, and trembles while it waits.
    const float wait = std::min(1.0f, m_gripAge / 0.3f) * std::max(0.0f, 1 - gone.length() * 8);
    const float out = 0.11f * std::min(1.0f, m_gripAge / 0.3f) + 0.42f * (1 - std::exp(-gone.length() * 1.5f));
    m_hand.setZ(mix(m_hand.z(), m_handStart.z() + out + wait * 0.014f * (std::sin(m_time * 5.2f) + 0.4f * std::sin(m_time * 13)), std::min(1.0f, dt * 14)));

    // Fingers close on it, so it gathers.
    const float gather = mix(1.0f, 0.38f, std::clamp(gone.length() * 3, 0.0f, 1.0f));
    const QVector3D lean(-0.045f * wait, -0.05f * wait, 0);
    for (Node &node : m_nodes)
        if (node.held) {
            node.before = node.at;
            const QVector3D to = m_hand + lean + QVector3D(node.grip.x() * gather, node.grip.y() * gather, node.grip.z() * gather
                                          + 0.02f * std::sin(node.u * 90 + node.v * 60) * (1 - gather));
            node.at += (to - node.at) * std::min(1.0f, dt * 40);
        }
}

// Film folded back on itself comes away at half the distance the hand has gone, along
// a line square to the pull. It sticks, then slips.
void FilmSheet::peel(float dt) {
    if (m_inHand < 0)
        return;
    const QVector3D gone = m_hand - m_handStart;
    const float far = gone.length() * (1 + m_eager * 0.6f) + m_eager * 0.12f;
    if (!m_giving && far - m_given > m_holds) {
        m_giving = true;
        m_holds = 0.03f + 0.11f * chance() * chance();
    }
    if (m_giving) {
        m_given = std::min(far, m_given + dt * (3.5f + 3 * std::max(0.0f, far - m_given) / 0.1f));
        if (far - m_given < 0.008f)
            m_giving = false;
    }
    m_tension = std::clamp((far - m_given) / 0.12f, 0.0f, 1.0f);

    Piece &piece = m_pieces[m_inHand];
    const QVector3D way = gone.lengthSquared() > 1e-8f ? gone.normalized() : QVector3D(-1, 0, 0);
    int loose = 0, count = 0;
    const int end = piece.first + piece.rows * piece.columns;
    for (int i = piece.first; i < end; ++i) {
        Node &node = m_nodes[i];
        if (node.stuck) {
            const float du = node.u - m_handStart.x(), dv = node.v - m_handStart.y();
            const float away = std::hypot(du, dv);
            const float along = away > 1e-4f ? (du * way.x() + dv * way.y()) / away : 1;
            if (away * (0.95f + 0.22f * node.cling) < m_given / (2 * std::max(along, 0.5f))) {
                setLoose(i);
                m_torn += 1.0f / m_nodes.size();
            }
        }
        if (!node.hidden) {
            ++count;
            loose += node.stuck ? 0 : 1;
        }
    }
    const float share = float(loose) / std::max(1, count);
    const bool strip = m_kind == Case && m_inHand == 2;
    if (strip) {
        m_progress = std::max(m_progress, share * 0.4f);
        if (share > 0.93f) {
            release(2, m_handSpeed * 0.4f);
            const QVector3D throwAway = m_handSpeed * 0.35f + QVector3D(0, 0.3f, 0.5f);
            for (int i = piece.first; i < end; ++i)
                if (m_nodes[i].held)
                    m_nodes[i].before = m_nodes[i].at - throwAway * Step;
            letGoOfHand();
            release(1, {-0.25f, 1.5f, 0.7f});
            m_stripDone = true;
            grab(0, m_aspect, StripBottom, 0.075f);
        }
        return;
    }
    const float from = m_kind == Case ? 0.4f : 0;
    m_progress = std::max(m_progress, from + (0.99f - from) * std::min(1.0f, share / 0.72f));
    if (share > 0.72f) {
        for (int i = 0; i < int(m_pieces.size()); ++i)
            if (!m_pieces[i].released) {
                m_torn += 0.12f;
                release(i, i == m_inHand ? m_handSpeed * 0.25f + QVector3D(0, 0, 0.4f) : QVector3D(0.9f, 0.5f, 0.8f));
            }
        m_progress = 1;
        m_offFor = 0;
    }
}

void FilmSheet::settle(float dt) {
    // A light breeze, so it drifts off rather than dropping like a cloth.
    const QVector3D air(-0.35f + 0.25f * std::sin(m_time * 2.1f), 0.1f * std::sin(m_time * 3.3f), 0.25f);
    for (const Piece &piece : m_pieces)
        for (int r = 0; r < piece.rows; ++r)
            for (int c = 0; c < piece.columns; ++c) {
                Node &node = m_nodes[piece.node(r, c)];
                if (node.stuck)
                    continue;
                node.loose = std::min(1.0f, node.loose + dt * 5);
                if (node.held)
                    continue;
                const QVector3D a = m_nodes[piece.node(std::min(r + 1, piece.rows - 1), c)].at
                                    - m_nodes[piece.node(std::max(r - 1, 0), c)].at;
                const QVector3D b = m_nodes[piece.node(r, std::min(c + 1, piece.columns - 1))].at
                                    - m_nodes[piece.node(r, std::max(c - 1, 0))].at;
                const QVector3D face = QVector3D::crossProduct(a, b).normalized();
                QVector3D speed = (node.at - node.before) / dt;
                const QVector3D wind = speed - air;
                speed -= face * QVector3D::dotProduct(face, wind) * std::min(1.0f, dt * 8);
                speed -= wind * std::min(1.0f, dt * 1.6f);
                speed.setY(speed.y() - Gravity * dt);
                const float fast = speed.length();
                if (fast > 9)
                    speed *= 9 / fast;
                node.before = node.at;
                node.at += speed * dt;
            }

    // Every link pulls its two ends toward its own length, over and over. This is
    // nearly all the work, so it runs on bare numbers.
    const bool crumpling = m_offFor >= 0;
    m_points.resize(m_nodes.size());
    for (size_t i = 0; i < m_nodes.size(); ++i) {
        const Node &node = m_nodes[i];
        m_points[i] = {node.at.x(), node.at.y(), node.at.z(), node.stuck || node.held ? 0.0f : 1.0f};
    }
    m_pulling.clear();
    for (Link &link : m_links) {
        const Point &a = m_points[link.a], &b = m_points[link.b];
        if (a.free + b.free == 0)
            continue;
        if (link.fold) {
            const float x = b.x - a.x, y = b.y - a.y, z = b.z - a.z;
            const float now = std::sqrt(x * x + y * y + z * z);
            // Folded sharply enough, film stays folded.
            if (now < link.rest * 0.8f)
                link.rest = std::max(link.rest * (1 - dt * (crumpling ? 5 : 2.5f)), Spacing * 0.7f);
        }
        m_pulling.push_back(link);
    }
    // Once it's falling there's no hand to keep up with.
    const int passes = crumpling ? 6 : 11;
    for (int pass = 0; pass < passes; ++pass)
        for (const Link &link : m_pulling) {
            Point &a = m_points[link.a], &b = m_points[link.b];
            const float x = b.x - a.x, y = b.y - a.y, z = b.z - a.z;
            const float square = x * x + y * y + z * z + 1e-10f, rest = link.rest * link.rest;
            if (link.fold && square > rest)
                continue;
            const float now = std::sqrt(square);
            const float fix = (now - link.rest) / now * link.give / (a.free + b.free);
            const float fa = fix * a.free, fb = fix * b.free;
            a.x += x * fa; a.y += y * fa; a.z += z * fa;
            b.x -= x * fb; b.y -= y * fb; b.z -= z * fb;
        }
    for (size_t i = 0; i < m_nodes.size(); ++i)
        if (m_points[i].free > 0)
            m_nodes[i].at = {m_points[i].x, m_points[i].y, m_points[i].z};

    // The box is still there.
    for (Node &node : m_nodes) {
        if (node.stuck || node.held || node.at.x() <= 0 || node.at.x() >= m_aspect || node.at.y() <= 0 || node.at.y() >= 1
            || node.at.z() >= 0.003f || node.at.z() <= -m_depth)
            continue;
        if (node.at.x() < 0.02f && node.at.z() < -0.02f)
            node.at.setX(-0.002f);
        else if (node.at.y() > 0.98f && node.at.z() < -0.02f)
            node.at.setY(1.002f);
        else if (node.at.x() > m_aspect - 0.02f && node.at.z() < -0.02f)
            node.at.setX(m_aspect + 0.002f);
        else
            node.at.setZ(0.003f);
    }
}

void FilmSheet::step(float dt) {
    m_time += dt;
    moveHand(dt);
    if (m_offFor < 0) {
        peel(dt);
    } else {
        m_offFor += dt;
        m_tension = 0;
        if (m_offFor > 0.10f && m_inHand >= 0)
            letGoOfHand();
    }
    settle(dt);
}

void FilmSheet::advance(float seconds) {
    if (m_nodes.empty() || gone())
        return;
    // A long wait between frames is a hitch, not time to catch up on.
    m_left += std::clamp(seconds, 0.0f, 0.05f);
    while (m_left >= Step) {
        m_left -= Step;
        step(Step);
    }
}

float FilmSheet::opacity() const {
    if (m_offFor < 0)
        return 1;
    const float t = std::clamp((m_offFor - FallSeconds * 0.5f) / (FallSeconds * 0.5f), 0.0f, 1.0f);
    return 1 - t * t * (3 - 2 * t);
}

float FilmSheet::takeTorn() {
    const float torn = m_torn;
    m_torn = 0;
    return torn;
}

bool FilmSheet::takeStripDone() {
    const bool done = m_stripDone;
    m_stripDone = false;
    return done;
}
