#include "wrapfilm.h"

#include <QSGGeometryNode>
#include <QSGMaterial>
#include <cmath>
#include <cstring>

namespace {
struct Vertex {
    float x, y;
    // Where on the film: along, down from the top, and 1 on the side of the box.
    float u, v, side;
    float nx, ny, nz;
    float ax, ay, az;
    // How loose, how far from the film's edge, how solid.
    float loose, edge, solid;
    // Where it is in front of you, in box heights.
    float px, py;
};

const QSGGeometry::AttributeSet &attributes() {
    static const QSGGeometry::Attribute each[] = {
        QSGGeometry::Attribute::create(0, 2, QSGGeometry::FloatType, true),
        QSGGeometry::Attribute::create(1, 3, QSGGeometry::FloatType),
        QSGGeometry::Attribute::create(2, 3, QSGGeometry::FloatType),
        QSGGeometry::Attribute::create(3, 3, QSGGeometry::FloatType),
        QSGGeometry::Attribute::create(4, 3, QSGGeometry::FloatType),
        QSGGeometry::Attribute::create(5, 2, QSGGeometry::FloatType),
    };
    static const QSGGeometry::AttributeSet set = {6, sizeof(Vertex), each};
    return set;
}

struct Look {
    float aspect = 1, depth = 0.1f, tight = 1, seed = 0, red = 1, green = 1, blue = 1;
};

class FilmMaterial : public QSGMaterial {
public:
    explicit FilmMaterial(bool shadow) : shadow(shadow) { setFlag(Blending); }
    QSGMaterialType *type() const override {
        static QSGMaterialType film, dark;
        return shadow ? &dark : &film;
    }
    QSGMaterialShader *createShader(QSGRendererInterface::RenderMode) const override;
    int compare(const QSGMaterial *other) const override { return this == other ? 0 : this < other ? -1 : 1; }
    bool shadow;
    Look look;
};

class FilmShader : public QSGMaterialShader {
public:
    explicit FilmShader(bool shadow) {
        setShaderFileName(VertexStage, ":/shaders/wrap.vert.qsb");
        setShaderFileName(FragmentStage, shadow ? ":/shaders/wrapshadow.frag.qsb" : ":/shaders/wrap.frag.qsb");
    }
    bool updateUniformData(RenderState &state, QSGMaterial *material, QSGMaterial *) override {
        char *to = state.uniformData()->data();
        const QMatrix4x4 matrix = state.combinedMatrix();
        std::memcpy(to, matrix.constData(), 64);
        const float opacity = state.opacity();
        std::memcpy(to + 64, &opacity, 4);
        const Look &look = static_cast<FilmMaterial *>(material)->look;
        std::memcpy(to + 68, &look, sizeof(Look));
        return true;
    }
};

QSGMaterialShader *FilmMaterial::createShader(QSGRendererInterface::RenderMode) const { return new FilmShader(shadow); }

QSGGeometryNode *makeNode(bool shadow) {
    auto *node = new QSGGeometryNode;
    auto *geometry = new QSGGeometry(attributes(), 0, 0, QSGGeometry::UnsignedIntType);
    geometry->setDrawingMode(QSGGeometry::DrawTriangles);
    geometry->setVertexDataPattern(QSGGeometry::StreamPattern);
    node->setGeometry(geometry);
    node->setMaterial(new FilmMaterial(shadow));
    node->setFlags(QSGNode::OwnsGeometry | QSGNode::OwnsMaterial);
    return node;
}
}

WrapFilm::WrapFilm(QQuickItem *parent) : QQuickItem(parent) {
    setFlag(ItemHasContents);
    connect(this, &WrapFilm::boxChanged, this, &QQuickItem::update);
}

void WrapFilm::begin() {
    if (m_box.height() <= 0)
        return;
    m_sheet.reset(m_cardboard ? FilmSheet::Shrink : FilmSheet::Case, float(m_box.width() / m_box.height()),
                  float(m_depth / m_box.height()), unsigned(m_seed * 100));
    m_on = true;
    emit onChanged();
    emit progressChanged();
    update();
}

void WrapFilm::clear() {
    if (!m_on)
        return;
    m_on = false;
    emit onChanged();
    update();
}

void WrapFilm::drag(qreal x, qreal y) {
    if (m_box.height() > 0)
        m_sheet.drag(float(x / m_box.height()), float(-y / m_box.height()));
}

void WrapFilm::advance(qreal seconds) {
    if (!m_on)
        return;
    const bool wasOff = m_sheet.off();
    const float before = m_sheet.progress();
    m_sheet.advance(float(seconds));
    update();
    if (m_sheet.progress() != before)
        emit progressChanged();
    if (const float torn = m_sheet.takeTorn(); torn > 0)
        emit tore(std::min(1.0f, torn * 12));
    if (m_sheet.takeStripDone())
        emit stripDone();
    if (m_sheet.off() && !wasOff)
        emit cameOff();
    if (m_on && m_sheet.gone()) {
        clear();
        emit finished();
    }
}

QSGNode *WrapFilm::updatePaintNode(QSGNode *old, UpdatePaintNodeData *) {
    if (!m_on) {
        delete old;
        return nullptr;
    }
    if (!old) {
        old = new QSGNode;
        old->appendChildNode(makeNode(true));
        old->appendChildNode(makeNode(false));
    }
    auto *shadow = static_cast<QSGGeometryNode *>(old->firstChild());
    auto *film = static_cast<QSGGeometryNode *>(old->lastChild());

    const auto &nodes = m_sheet.nodes();
    const auto &pieces = m_sheet.pieces();
    int vertices = 0, indices = 0;
    // The column at the corner is there twice, once for each face, so the corner is
    // sharp until the film comes off it.
    std::vector<int> corners;
    for (const auto &piece : pieces) {
        int corner = -1;
        for (int c = 0; c < piece.columns; ++c)
            if (std::abs(nodes[piece.node(0, c)].u) < 1e-5f && c > 0)
                corner = c;
        corners.push_back(corner);
        const int columns = piece.columns + (corner >= 0 ? 1 : 0);
        vertices += piece.rows * columns;
        indices += (piece.rows - 1) * (piece.columns - 1) * 6;
    }
    for (auto *node : {shadow, film})
        node->geometry()->allocate(vertices, indices);

    const float s = float(std::sin(m_angle)), c0 = float(std::cos(m_angle));
    const float height = float(m_box.height()), eye = float(m_eye) / height;
    const float aspect = m_sheet.aspect(), depth = m_sheet.depth();
    const auto turned = [&](const QVector3D &p) { return QVector3D(p.x() * c0 + p.z() * s, p.y(), -p.x() * s + p.z() * c0); };
    const auto shown = [&](const QVector3D &p, float &x, float &y) {
        const QVector3D seen = turned(p);
        // Nothing comes closer than half way to the eye.
        const float shrink = 1 / std::max(0.5f, 1 - seen.z() / eye);
        x = float(m_cornerX) + seen.x() * shrink * height;
        y = float(m_floorY) - seen.y() * shrink * height;
    };
    const float all = m_sheet.opacity();

    auto *out = static_cast<Vertex *>(film->geometry()->vertexData());
    auto *dark = static_cast<Vertex *>(shadow->geometry()->vertexData());
    auto *order = film->geometry()->indexDataAsUInt();
    int start = 0;
    for (size_t p = 0; p < pieces.size(); ++p) {
        const auto &piece = pieces[p];
        const int corner = corners[p];
        const int columns = piece.columns + (corner >= 0 ? 1 : 0);
        for (int r = 0; r < piece.rows; ++r)
            for (int column = 0; column < columns; ++column) {
                const int c = corner >= 0 && column > corner ? column - 1 : column;
                const bool side = corner >= 0 && column <= corner;
                const auto &node = nodes[piece.node(r, c)];
                const auto &up = nodes[piece.node(std::min(r + 1, piece.rows - 1), c)].at;
                const auto &down = nodes[piece.node(std::max(r - 1, 0), c)].at;
                const auto &right = nodes[piece.node(r, std::min(c + 1, piece.columns - 1))].at;
                const auto &left = nodes[piece.node(r, std::max(c - 1, 0))].at;
                // Flat against its face while it's stuck, its own shape once it isn't.
                const QVector3D flat = side ? QVector3D(-1, 0, 0) : QVector3D(0, 0, 1);
                const QVector3D level = side ? QVector3D(0, 0, 1) : QVector3D(1, 0, 0);
                QVector3D along = right - left;
                QVector3D normal = QVector3D::crossProduct(along, up - down).normalized();
                along.normalize();
                normal = turned(flat * (1 - node.loose) + normal * node.loose);
                along = turned(level * (1 - node.loose) + along * node.loose);

                Vertex vertex;
                shown(node.at, vertex.x, vertex.y);
                vertex.u = side ? node.u + depth : node.u;
                vertex.v = 1 - node.v;
                vertex.side = side ? 1 : 0;
                vertex.nx = normal.x(); vertex.ny = normal.y(); vertex.nz = normal.z();
                vertex.ax = along.x(); vertex.ay = along.y(); vertex.az = along.z();
                vertex.loose = node.loose;
                vertex.edge = node.edge;
                vertex.solid = (node.hidden ? node.loose : 1) * all;
                const QVector3D seen = turned(node.at);
                vertex.px = seen.x();
                vertex.py = seen.y() - 0.5f;
                out[start + r * columns + column] = vertex;

                // Its shadow on the front: down and to the right, softer the further off.
                const float off = std::max(0.0f, node.at.z());
                const QVector3D cast(node.at.x() + off * 0.35f, node.at.y() - off * 0.30f, 0);
                shown(cast, vertex.x, vertex.y);
                vertex.px = cast.x() / aspect;
                vertex.py = cast.y();
                vertex.solid = all * node.loose * std::min(1.0f, off * 14) / (1 + off * 5);
                dark[start + r * columns + column] = vertex;
            }
        for (int r = 0; r + 1 < piece.rows; ++r)
            for (int column = 0; column + 1 < columns; ++column) {
                if (column == corner)
                    continue;
                const quint32 a = start + r * columns + column, b = a + 1, c = a + columns, d = c + 1;
                for (const quint32 at : {a, b, c, b, d, c})
                    *order++ = at;
            }
        start += piece.rows * columns;
    }
    std::memcpy(shadow->geometry()->indexData(), film->geometry()->indexData(), size_t(indices) * 4);

    for (auto *node : {shadow, film}) {
        static_cast<FilmMaterial *>(node->material())->look = {aspect, depth, m_cardboard ? 1.0f : 0.0f, float(m_seed), m_lit.x(), m_lit.y(), m_lit.z()};
        node->markDirty(QSGNode::DirtyGeometry | QSGNode::DirtyMaterial);
    }
    return old;
}
