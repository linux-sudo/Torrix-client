#include "TorrentSession.h"
#include <QStandardPaths>
#include <algorithm>
#include <libtorrent/add_torrent_params.hpp>
#include <libtorrent/alert_types.hpp>
#include <libtorrent/magnet_uri.hpp>
#include <libtorrent/settings_pack.hpp>
#include <libtorrent/torrent_info.hpp>
#include <libtorrent/load_torrent.hpp>
#include <libtorrent/torrent_status.hpp>

static lt::settings_pack makePack() {
    lt::settings_pack p;
    p.set_str(lt::settings_pack::user_agent, "Torrix/1.0");
    p.set_str(lt::settings_pack::listen_interfaces, "0.0.0.0:6881,[::]:6881");
    p.set_int(lt::settings_pack::alert_mask, lt::alert_category::error);
    p.set_bool(lt::settings_pack::enable_dht, true);
    return p;
}

TorrentSession::TorrentSession(QObject *parent)
    : QAbstractListModel(parent), ses_(makePack()) {
    savePath_ = QStandardPaths::writableLocation(QStandardPaths::DownloadLocation);
    connect(&timer_, &QTimer::timeout, this, &TorrentSession::poll);
    timer_.start(500);
}

QString TorrentSession::fmt(qint64 b) {
    const double k = 1024.0;
    if (b >= k * k * k) return QString::number(b / (k * k * k), 'f', 2) + " GiB";
    if (b >= k * k) return QString::number(b / (k * k), 'f', 1) + " MiB";
    if (b >= k) return QString::number(b / k, 'f', 0) + " KiB";
    return QString::number(b) + " B";
}

QHash<int, QByteArray> TorrentSession::roleNames() const {
    return {{NameRole, "name"}, {SizeRole, "size"}, {ProgressRole, "progress"},
            {StateRole, "state"}, {DownRole, "down"}, {UpRole, "up"},
            {SeedsRole, "seeds"}, {EtaRole, "eta"}, {PausedRole, "paused"}};
}

QVariant TorrentSession::data(const QModelIndex &idx, int role) const {
    if (!idx.isValid() || idx.row() >= rows_.size()) return {};
    const Row &r = rows_[idx.row()];
    switch (role) {
    case NameRole: return r.name;
    case SizeRole: return fmt(r.size);
    case ProgressRole: return r.progress;
    case StateRole: return r.state;
    case DownRole: return r.down ? fmt(r.down) + "/s" : "-";
    case UpRole: return r.up ? fmt(r.up) + "/s" : "-";
    case SeedsRole: return r.seeds;
    case PausedRole: return r.paused;
    case EtaRole: {
        if (r.eta < 0) return QString::fromUtf8("\xE2\x88\x9E");
        if (r.eta > 86400) return ">1d";
        if (r.eta > 3600) return QString("%1h %2m").arg(r.eta / 3600).arg(r.eta % 3600 / 60);
        if (r.eta > 60) return QString("%1m %2s").arg(r.eta / 60).arg(r.eta % 60);
        return QString("%1s").arg(r.eta);
    }
    }
    return {};
}

void TorrentSession::addMagnet(const QString &uri) {
    lt::error_code ec;
    lt::add_torrent_params p = lt::parse_magnet_uri(uri.trimmed().toStdString(), ec);
    if (ec) return;
    p.save_path = savePath_.toStdString();
    ses_.add_torrent(p, ec);
}

void TorrentSession::addFile(const QUrl &file) {
    try {
        lt::add_torrent_params p = lt::load_torrent_file(file.toLocalFile().toStdString());
        p.save_path = savePath_.toStdString();
        lt::error_code ec;
        ses_.add_torrent(p, ec);
    } catch (...) {
        // invalid or unreadable .torrent file: ignore
    }
}

void TorrentSession::pause(int i) {
    if (i < 0 || i >= rows_.size()) return;
    rows_[i].h.unset_flags(lt::torrent_flags::auto_managed);
    rows_[i].h.pause();
}

void TorrentSession::resume(int i) {
    if (i < 0 || i >= rows_.size()) return;
    rows_[i].h.set_flags(lt::torrent_flags::auto_managed);
    rows_[i].h.resume();
}

void TorrentSession::remove(int i) {
    if (i < 0 || i >= rows_.size()) return;
    ses_.remove_torrent(rows_[i].h);  // keeps downloaded files on disk
}

void TorrentSession::poll() {
    std::vector<lt::alert *> alerts;
    ses_.pop_alerts(&alerts);  // drain queue
    std::vector<lt::torrent_handle> hs = ses_.get_torrents();

    for (int i = rows_.size() - 1; i >= 0; --i) {
        bool alive = std::any_of(hs.begin(), hs.end(),
                                 [&](const lt::torrent_handle &h) { return h == rows_[i].h; });
        if (!alive) { beginRemoveRows({}, i, i); rows_.remove(i); endRemoveRows(); }
    }
    down_ = up_ = 0;
    for (const auto &h : hs) {
        if (!h.is_valid()) continue;
        int i = -1;
        for (int k = 0; k < rows_.size(); ++k) if (rows_[k].h == h) { i = k; break; }
        if (i < 0) {
            beginInsertRows({}, rows_.size(), rows_.size());
            Row nr; nr.h = h; rows_.push_back(nr);
            endInsertRows();
            i = rows_.size() - 1;
        }
        lt::torrent_status st = h.status();
        Row &r = rows_[i];
        r.name = QString::fromStdString(st.name);
        r.size = st.total_wanted;
        r.progress = st.progress;
        r.down = st.download_payload_rate;
        r.up = st.upload_payload_rate;
        r.seeds = st.num_seeds;
        r.paused = bool(st.flags & lt::torrent_flags::paused);
        r.eta = r.down > 0 ? (st.total_wanted - st.total_wanted_done) / r.down : -1;
        if (st.errc) r.state = "Error";
        else if (r.paused) r.state = "Paused";
        else switch (st.state) {
            case lt::torrent_status::downloading_metadata: r.state = "Fetching metadata"; break;
            case lt::torrent_status::downloading: r.state = "Downloading"; break;
            case lt::torrent_status::finished:
            case lt::torrent_status::seeding: r.state = "Seeding"; break;
            default: r.state = "Checking"; break;
        }
        down_ += r.down; up_ += r.up;
    }
    if (!rows_.isEmpty()) emit dataChanged(index(0), index(rows_.size() - 1));
    emit ratesChanged();
}
