#pragma once

#include <QVector3D>
#include <random>
#include <vector>

// The wrap coming off a box: thin film as a net of points, pulled away by a hand.
// Kept apart from the drawing so it can be tested without a screen.
//
// Measured in box heights. x runs along the front from the corner you see, y up from
// the shelf, z out of the front toward you. On the film itself, u runs along the side
// (below zero) and then the front, and v from bottom to top.
class FilmSheet {
public:
    enum Kind { Shrink, Case };

    struct Node {
        QVector3D at, before;
        float u = 0, v = 0;
        // How hard this spot clings, and how far it is from the film's own edge.
        float cling = 0, edge = 0;
        // 0 stuck to the box, 1 loose for a while.
        float loose = 0;
        bool held = false, stuck = true;
        // Folded round the back, top or far side, where you can't see it yet.
        bool hidden = false;
        QVector3D grip;
    };
    struct Piece {
        int rows = 0, columns = 0, first = 0;
        bool released = false;
        int node(int row, int column) const { return first + row * columns + column; }
    };

    void reset(Kind kind, float aspect, float depth, unsigned seed);

    // Which way the hand is going, 1 at most. Up and right are positive.
    void pull(float x, float y);
    // Or straight to a place, for a mouse: how far it has been dragged.
    void drag(float x, float y);
    // It does the rest itself.
    void finish();
    void advance(float seconds);

    const std::vector<Node> &nodes() const { return m_nodes; }
    const std::vector<Piece> &pieces() const { return m_pieces; }
    float aspect() const { return m_aspect; }
    float depth() const { return m_depth; }

    // 0 sealed, 1 all of it off the box. Never goes back.
    float progress() const { return m_progress; }
    // The last of it has let go, and it's falling.
    bool off() const { return m_offFor >= 0; }
    bool gone() const { return m_offFor >= FallSeconds; }
    float opacity() const;
    // How much came unstuck since this was last asked, as a share of the box, and
    // how tight the film is now.
    float takeTorn();
    bool takeStripDone();
    float tension() const { return m_tension; }

    static constexpr float FallSeconds = 1.35f;

private:
    struct Link {
        int a, b;
        float rest, give;
        bool fold;
    };
    QVector3D place(float u, float v, bool *hidden = nullptr) const;
    int addPiece(const std::vector<std::vector<QPointF>> &net);
    void grab(int piece, float u, float v, float radius);
    void letGoOfHand();
    void setLoose(int node);
    void step(float dt);
    void moveHand(float dt);
    void peel(float dt);
    void settle(float dt);
    void release(int piece, QVector3D push);
    float chance() { return std::uniform_real_distribution<float>(0, 1)(m_random); }

    Kind m_kind = Shrink;
    float m_aspect = 1, m_depth = 0.1f;
    std::mt19937 m_random;
    std::vector<Node> m_nodes;
    std::vector<Piece> m_pieces;
    std::vector<Link> m_links;
    struct Point { float x, y, z, free; };
    std::vector<Point> m_points;
    std::vector<Link> m_pulling;

    // What the hand has hold of, and how far it has gone.
    int m_inHand = -1;
    QVector3D m_handStart, m_hand, m_handSpeed;
    float m_gripAge = 0, m_idle = 0;
    QVector3D m_want, m_dragTo, m_dragFrom;
    bool m_dragging = false, m_auto = false;
    float m_autoFor = 0;
    // The film gives in jerks: how far it has given, and how far it holds next.
    float m_given = 0, m_holds = 0.06f, m_eager = 0;
    bool m_giving = false;

    float m_time = 0, m_left = 0;
    float m_progress = 0, m_torn = 0, m_tension = 0, m_offFor = -1, m_reach = 1;
    bool m_stripDone = false;
};
