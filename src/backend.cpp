#include "backend.h"

#include <algorithm>
#include <cmath>

namespace {

// A 68 by 105 metre pitch. Yellow defends the goal at 105 metres and blue the
// goal at 0, each in a 4-3-3 that stays inside its own half (the halfway line
// is 52.5). Blue is the mirror, so each number keeps its side of the team.
QVector<Piece> kickoff() {
    const double width = 68;
    const double length = 105;
    const struct {
        int number;
        double x;
        double y;
    } yellow[] = {
        {1, 34, 100}, {2, 60, 87}, {3, 8, 87},  {4, 24, 91}, {5, 44, 91}, {6, 34, 78},
        {7, 56, 69},  {8, 18, 75}, {9, 34, 67}, {10, 50, 75}, {11, 12, 69},
    };

    QVector<Piece> pieces;
    for (const auto &spot : yellow)
        pieces.append(Piece{0, spot.number, spot.x / width, spot.y / length, false});
    for (const auto &spot : yellow) {
        pieces.append(Piece{1, spot.number, (width - spot.x) / width, (length - spot.y) / length, false});
    }
    pieces.append(Piece{-1, 0, 0.5, 0.5, true});
    return pieces;
}

} // namespace

PieceModel::PieceModel(QObject *parent) : QAbstractListModel(parent), m_pieces(kickoff()) {}

int PieceModel::rowCount(const QModelIndex &parent) const {
    return parent.isValid() ? 0 : m_pieces.size();
}

QVariant PieceModel::data(const QModelIndex &index, int role) const {
    if (!index.isValid() || index.row() < 0 || index.row() >= m_pieces.size())
        return {};
    const Piece &piece = m_pieces.at(index.row());
    switch (role) {
    case TeamRole:
        return piece.team;
    case NumberRole:
        return piece.number;
    case URole:
        return piece.u;
    case VRole:
        return piece.v;
    case BallRole:
        return piece.ball;
    default:
        return {};
    }
}

QHash<int, QByteArray> PieceModel::roleNames() const {
    return {{TeamRole, "team"}, {NumberRole, "number"}, {URole, "u"}, {VRole, "v"}, {BallRole, "ball"}};
}

int PieceModel::teamAt(int row) const {
    return row >= 0 && row < m_pieces.size() ? m_pieces.at(row).team : -1;
}

int PieceModel::numberAt(int row) const {
    return row >= 0 && row < m_pieces.size() ? m_pieces.at(row).number : 0;
}

double PieceModel::uAt(int row) const {
    return row >= 0 && row < m_pieces.size() ? m_pieces.at(row).u : 0.5;
}

double PieceModel::vAt(int row) const {
    return row >= 0 && row < m_pieces.size() ? m_pieces.at(row).v : 0.5;
}

bool PieceModel::ballAt(int row) const {
    return row >= 0 && row < m_pieces.size() && m_pieces.at(row).ball;
}

QPointF PieceModel::position(int row) const {
    return QPointF(uAt(row), vAt(row));
}

bool PieceModel::setPosition(int row, double u, double v) {
    if (row < 0 || row >= m_pieces.size())
        return false;
    Piece &piece = m_pieces[row];
    if (piece.u == u && piece.v == v)
        return false;
    piece.u = u;
    piece.v = v;
    const QModelIndex changed = index(row);
    emit dataChanged(changed, changed, {URole, VRole});
    return true;
}

QVector<QPointF> PieceModel::snapshot() const {
    QVector<QPointF> positions;
    positions.reserve(m_pieces.size());
    for (const Piece &piece : m_pieces)
        positions.append(QPointF(piece.u, piece.v));
    return positions;
}

void PieceModel::restore(const QVector<QPointF> &positions) {
    if (positions.size() != m_pieces.size())
        return;
    for (int row = 0; row < m_pieces.size(); ++row) {
        m_pieces[row].u = positions.at(row).x();
        m_pieces[row].v = positions.at(row).y();
    }
    emit dataChanged(index(0), index(m_pieces.size() - 1), {URole, VRole});
}

bool PieceModel::atFormation() const {
    const QVector<Piece> formed = kickoff();
    if (formed.size() != m_pieces.size())
        return false;
    for (int row = 0; row < formed.size(); ++row) {
        if (formed.at(row).u != m_pieces.at(row).u || formed.at(row).v != m_pieces.at(row).v)
            return false;
    }
    return true;
}

void PieceModel::resetToFormation() {
    const QVector<Piece> formed = kickoff();
    for (int row = 0; row < m_pieces.size() && row < formed.size(); ++row) {
        m_pieces[row].u = formed.at(row).u;
        m_pieces[row].v = formed.at(row).v;
    }
    if (!m_pieces.isEmpty())
        emit dataChanged(index(0), index(m_pieces.size() - 1), {URole, VRole});
}

Backend::Backend(QObject *parent) : QObject(parent) {}

void Backend::setVertical(bool vertical) {
    if (m_vertical == vertical)
        return;
    m_vertical = vertical;
    emit verticalChanged();
}

void Backend::toggleVertical() {
    setVertical(!m_vertical);
}

void Backend::cycleZones() {
    m_zones = (m_zones + 1) % 5;
    emit zonesChanged();
}

void Backend::setSelected(int index) {
    if (!valid(index))
        index = -1;
    if (m_selected == index)
        return;
    m_selected = index;
    emit selectedChanged();
}

void Backend::selectNext(int delta) {
    const int count = m_pieces.rowCount();
    if (count == 0 || delta == 0)
        return;
    if (m_selected < 0) {
        setSelected(delta > 0 ? 0 : count - 1);
        return;
    }
    int next = m_selected + (delta > 0 ? 1 : -1);
    if (next < 0)
        next = count - 1;
    if (next >= count)
        next = 0;
    setSelected(next);
}

bool Backend::valid(int index) const {
    return index >= 0 && index < m_pieces.rowCount();
}

double Backend::clampCoord(double value) {
    if (!std::isfinite(value))
        return 0.5;
    return std::clamp(value, -1.0, 2.0);
}

void Backend::pushUndo(const QVector<QPointF> &before) {
    m_undo.append(before);
    if (m_undo.size() > 80)
        m_undo.removeFirst();
    m_redo.clear();
    emit historyChanged();
}

void Backend::place(int index, double u, double v) {
    if (!valid(index))
        return;
    u = clampCoord(u);
    v = clampCoord(v);
    const QVector<QPointF> before = m_pieces.snapshot();
    if (!m_pieces.setPosition(index, u, v))
        return;
    pushUndo(before);
}

void Backend::beginDrag(int index) {
    if (!valid(index))
        return;
    m_dragIndex = index;
    m_dragStart = m_pieces.position(index);
    setSelected(index);
}

void Backend::dragTo(int index, double u, double v) {
    if (index != m_dragIndex)
        return;
    m_pieces.setPosition(index, clampCoord(u), clampCoord(v));
}

void Backend::endDrag(int index) {
    if (index != m_dragIndex)
        return;
    const QPointF end = m_pieces.position(index);
    m_dragIndex = -1;
    if (end == m_dragStart)
        return;
    // The snapshot already has the magnet where it was dropped. Putting the
    // start back into that copy is the board as it was before the drag.
    QVector<QPointF> before = m_pieces.snapshot();
    before[index] = m_dragStart;
    pushUndo(before);
}

void Backend::nudge(double du, double dv) {
    if (!valid(m_selected))
        return;
    place(m_selected, m_pieces.uAt(m_selected) + du, m_pieces.vAt(m_selected) + dv);
}

void Backend::undo() {
    if (m_undo.isEmpty())
        return;
    m_redo.append(m_pieces.snapshot());
    m_pieces.restore(m_undo.takeLast());
    emit historyChanged();
}

void Backend::redo() {
    if (m_redo.isEmpty())
        return;
    m_undo.append(m_pieces.snapshot());
    m_pieces.restore(m_redo.takeLast());
    emit historyChanged();
}

bool Backend::atFormation() const {
    return m_pieces.atFormation();
}

void Backend::resetFormation() {
    const QVector<QPointF> before = m_pieces.snapshot();
    m_pieces.resetToFormation();
    if (m_pieces.snapshot() == before)
        return;
    pushUndo(before);
}
