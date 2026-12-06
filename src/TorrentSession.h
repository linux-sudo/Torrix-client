#pragma once
#include <QAbstractListModel>
#include <QTimer>
#include <QUrl>
#include <libtorrent/session.hpp>
#include <libtorrent/torrent_handle.hpp>

class TorrentSession : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(QString downRate READ downRate NOTIFY ratesChanged)
    Q_PROPERTY(QString upRate READ upRate NOTIFY ratesChanged)
public:
    enum Role { NameRole = Qt::UserRole + 1, SizeRole, ProgressRole, StateRole,
                DownRole, UpRole, SeedsRole, EtaRole, PausedRole };
    explicit TorrentSession(QObject *parent = nullptr);
    int rowCount(const QModelIndex & = {}) const override { return rows_.size(); }
    QVariant data(const QModelIndex &idx, int role) const override;
    QHash<int, QByteArray> roleNames() const override;
    QString downRate() const { return fmt(down_) + "/s"; }
    QString upRate() const { return fmt(up_) + "/s"; }

    Q_INVOKABLE void addMagnet(const QString &uri);
    Q_INVOKABLE void addFile(const QUrl &file);
    Q_INVOKABLE void pause(int row);
    Q_INVOKABLE void resume(int row);
    Q_INVOKABLE void remove(int row);
signals:
    void ratesChanged();
private:
    struct Row {
        lt::torrent_handle h;
        QString name, state;
        qint64 size = 0, down = 0, up = 0, eta = -1;
        double progress = 0;
        int seeds = 0;
        bool paused = false;
    };
    void poll();
    static QString fmt(qint64 bytes);
    lt::session ses_;
    QVector<Row> rows_;
    qint64 down_ = 0, up_ = 0;
    QTimer timer_;
    QString savePath_;
};
