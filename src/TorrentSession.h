#pragma once
#include <QAbstractListModel>
#include <QStringList>
#include <QTimer>
#include <QUrl>
#include <QVariantMap>
#include <libtorrent/session.hpp>
#include <libtorrent/torrent_handle.hpp>

class TorrentSession : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(QString downRate READ downRate NOTIFY ratesChanged)
    Q_PROPERTY(QString upRate READ upRate NOTIFY ratesChanged)
    Q_PROPERTY(QVariantMap counts READ counts NOTIFY countsChanged)
    Q_PROPERTY(QStringList categories READ categories NOTIFY categoriesChanged)
public:
    enum Role { NameRole = Qt::UserRole + 1, SizeRole, ProgressRole, StatusRole, DownRole, UpRole,
                SeedsRole, EtaRole, PausedRole, CategoryRole, ActiveRole, CompletedRole };
    explicit TorrentSession(QObject *parent = nullptr);
    ~TorrentSession() override;
    int rowCount(const QModelIndex & = {}) const override { return rows_.size(); }
    QVariant data(const QModelIndex &idx, int role) const override;
    QHash<int, QByteArray> roleNames() const override;
    QString downRate() const { return fmt(down_) + "/s"; }
    QString upRate() const { return fmt(up_) + "/s"; }
    QVariantMap counts() const { return counts_; }
    QStringList categories() const { return catList_; }

    Q_INVOKABLE void addMagnet(const QString &uri, const QString &cat = QString());
    Q_INVOKABLE void addFile(const QUrl &file);
    Q_INVOKABLE void pause(int row);
    Q_INVOKABLE void resume(int row);
    Q_INVOKABLE void remove(int row);
    Q_INVOKABLE void addCategory(const QString &name);
    Q_INVOKABLE void setCategory(int row, const QString &name);
    Q_INVOKABLE QVariantMap settings() const { return cfg_; }
    Q_INVOKABLE void applySettings(const QVariantMap &c);
    Q_INVOKABLE QVariantList details(int row, const QString &kind);
signals:
    void ratesChanged();
    void countsChanged();
    void categoriesChanged();
private:
    struct Row {
        lt::torrent_handle h;
        QString name, status, hash, category;
        qint64 size = 0, down = 0, up = 0, eta = -1;
        double progress = 0;
        int seeds = 0;
        bool paused = false, active = false, completed = false;
    };
    void poll();
    void save();
    void restore();
    static QString fmt(qint64 bytes);
    QVariantMap cfg_;          // must stay before ses_
    lt::session ses_;
    QVector<Row> rows_;
    QHash<QString, QString> cats_;  // info hash -> category
    QStringList catList_;
    QVariantMap counts_;
    qint64 down_ = 0, up_ = 0;
    QTimer timer_;
    int tick_ = 0;
    bool polled_ = false;
};
