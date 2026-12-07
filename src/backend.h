#pragma once

#include <QAbstractListModel>
#include <QObject>
#include <QPointF>
#include <QVector>

// One magnet on the board. Coordinates are the pitch, not the window:
// u runs across the width from the left touchline, v runs from blue's goal
// line to yellow's. Values outside 0..1 sit on the board around the pitch.
struct Piece {
    int team = 0;
    int number = 0;
    double u = 0.5;
    double v = 0.5;
    bool ball = false;
};

class PieceModel : public QAbstractListModel {
    Q_OBJECT

public:
    enum Roles { TeamRole = Qt::UserRole + 1, NumberRole, URole, VRole, BallRole };

    explicit PieceModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    int teamAt(int row) const;
    int numberAt(int row) const;
    double uAt(int row) const;
    double vAt(int row) const;
    bool ballAt(int row) const;
    QPointF position(int row) const;

    // False when the magnet was already there, so a click is not a move.
    bool setPosition(int row, double u, double v);
    QVector<QPointF> snapshot() const;
    void restore(const QVector<QPointF> &positions);
    void resetToFormation();
    bool atFormation() const;

private:
    QVector<Piece> m_pieces;
};

// The tactics board: twenty-two numbered magnets, one ball, and the chalk
// overlays. Positions survive a turn of the pitch because they live on the
// pitch, and the window only decides how to draw them.
class Backend : public QObject {
    Q_OBJECT
    Q_PROPERTY(PieceModel *pieces READ pieces CONSTANT)
    Q_PROPERTY(bool vertical READ vertical WRITE setVertical NOTIFY verticalChanged)
    Q_PROPERTY(int zones READ zones NOTIFY zonesChanged)
    Q_PROPERTY(int selected READ selected WRITE setSelected NOTIFY selectedChanged)
    Q_PROPERTY(bool canUndo READ canUndo NOTIFY historyChanged)
    Q_PROPERTY(bool canRedo READ canRedo NOTIFY historyChanged)

public:
    explicit Backend(QObject *parent = nullptr);

    PieceModel *pieces() { return &m_pieces; }
    bool vertical() const { return m_vertical; }
    int zones() const { return m_zones; }
    int selected() const { return m_selected; }
    bool canUndo() const { return !m_undo.isEmpty(); }
    bool canRedo() const { return !m_redo.isEmpty(); }

    int pieceCount() const { return m_pieces.rowCount(); }
    int teamAt(int index) const { return m_pieces.teamAt(index); }
    int numberAt(int index) const { return m_pieces.numberAt(index); }
    // Invokable so the window can turn a key or a drag into a pitch coordinate.
    Q_INVOKABLE double uAt(int index) const { return m_pieces.uAt(index); }
    Q_INVOKABLE double vAt(int index) const { return m_pieces.vAt(index); }
    Q_INVOKABLE bool ballAt(int index) const { return m_pieces.ballAt(index); }

    Q_INVOKABLE void setVertical(bool vertical);
    Q_INVOKABLE void toggleVertical();
    // Space walks the chalk overlays: off, halves, thirds, channels, squares.
    Q_INVOKABLE void cycleZones();
    Q_INVOKABLE void setSelected(int index);
    Q_INVOKABLE void selectNext(int delta);

    // One undo step. The window uses this for the arrow keys.
    Q_INVOKABLE void place(int index, double u, double v);
    // A drag is one undo step, however many times the pointer moves.
    Q_INVOKABLE void beginDrag(int index);
    Q_INVOKABLE void dragTo(int index, double u, double v);
    Q_INVOKABLE void endDrag(int index);
    Q_INVOKABLE void nudge(double du, double dv);

    Q_INVOKABLE void undo();
    Q_INVOKABLE void redo();
    Q_INVOKABLE void resetFormation();
    // True when every magnet is still on its kickoff spot, so closing loses nothing.
    Q_INVOKABLE bool atFormation() const;

signals:
    void verticalChanged();
    void zonesChanged();
    void selectedChanged();
    void historyChanged();

private:
    bool valid(int index) const;
    static double clampCoord(double value);
    void pushUndo(const QVector<QPointF> &before);

    PieceModel m_pieces;
    bool m_vertical = false;
    int m_zones = 0;
    int m_selected = -1;
    int m_dragIndex = -1;
    QPointF m_dragStart;
    QVector<QVector<QPointF>> m_undo;
    QVector<QVector<QPointF>> m_redo;
};
