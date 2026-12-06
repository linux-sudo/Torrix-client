#include "TorrentSession.h"
#include <QDateTime>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSettings>
#include <QStandardPaths>
#include <algorithm>
#include <sstream>
#include <libtorrent/add_torrent_params.hpp>
#include <libtorrent/alert_types.hpp>
#include <libtorrent/announce_entry.hpp>
#include <libtorrent/load_torrent.hpp>
#include <libtorrent/magnet_uri.hpp>
#include <libtorrent/peer_info.hpp>
#include <libtorrent/settings_pack.hpp>
#include <libtorrent/torrent_info.hpp>
#include <libtorrent/torrent_status.hpp>

static QVariantMap defaults() {
    return {{"savePath", QStandardPaths::writableLocation(QStandardPaths::DownloadLocation)},
            {"dlLimit", 0}, {"ulLimit", 0}, {"port", 6881}, {"maxConn", 200},
            {"dht", true}, {"lsd", true}, {"upnp", true}, {"enc", 0},
            {"proxyType", 0}, {"proxyHost", ""}, {"proxyPort", 1080},
            {"maxDl", 5}, {"maxSeed", 5}, {"dark", true}};
}
static QVariantMap loadCfg() {
    QSettings q("Torrix", "Torrix");
    QVariantMap m = defaults();
    for (auto it = m.begin(); it != m.end(); ++it) {
        QVariant v = q.value("cfg/" + it.key(), it.value());
        v.convert(it.value().userType());
        it.value() = v;
    }
    return m;
}
static lt::settings_pack makePack(const QVariantMap &c) {
    using sp = lt::settings_pack;
    sp p;
    p.set_str(sp::user_agent, "Torrix/1.0");
    p.set_str(sp::listen_interfaces, QString("0.0.0.0:%1,[::]:%1").arg(c["port"].toInt()).toStdString());
    p.set_int(sp::alert_mask, lt::alert_category::error);
    p.set_int(sp::download_rate_limit, c["dlLimit"].toInt() * 1024);
    p.set_int(sp::upload_rate_limit, c["ulLimit"].toInt() * 1024);
    p.set_int(sp::connections_limit, c["maxConn"].toInt());
    p.set_bool(sp::enable_dht, c["dht"].toBool());
    p.set_bool(sp::enable_lsd, c["lsd"].toBool());
    p.set_bool(sp::enable_upnp, c["upnp"].toBool());
    p.set_bool(sp::enable_natpmp, c["upnp"].toBool());
    int e = c["enc"].toInt();
    int pol = e == 1 ? sp::pe_forced : e == 2 ? sp::pe_disabled : sp::pe_enabled;
    p.set_int(sp::out_enc_policy, pol);
    p.set_int(sp::in_enc_policy, pol);
    int pt = c["proxyType"].toInt();
    p.set_int(sp::proxy_type, pt == 1 ? sp::socks5 : pt == 2 ? sp::http : sp::none);
    p.set_str(sp::proxy_hostname, c["proxyHost"].toString().toStdString());
    p.set_int(sp::proxy_port, c["proxyPort"].toInt());
    p.set_bool(sp::proxy_peer_connections, pt != 0);
    p.set_bool(sp::proxy_tracker_connections, pt != 0);
    p.set_bool(sp::proxy_hostnames, pt != 0);
    p.set_int(sp::active_downloads, c["maxDl"].toInt());
    p.set_int(sp::active_seeds, c["maxSeed"].toInt());
    p.set_int(sp::active_limit, 500);
    return p;
}
static QString hex(const lt::sha1_hash &h) {
    std::ostringstream o; o << h; return QString::fromStdString(o.str());
}

TorrentSession::TorrentSession(QObject *parent)
    : QAbstractListModel(parent), cfg_(loadCfg()), ses_(makePack(cfg_)) {
    restore();
    connect(&timer_, &QTimer::timeout, this, &TorrentSession::poll);
    timer_.start(500);
}
TorrentSession::~TorrentSession() { save(); }

QString TorrentSession::fmt(qint64 b) {
    const double k = 1024.0;
    if (b >= k * k * k) return QString::number(b / (k * k * k), 'f', 2) + " GiB";
    if (b >= k * k) return QString::number(b / (k * k), 'f', 1) + " MiB";
    if (b >= k) return QString::number(b / k, 'f', 0) + " KiB";
    return QString::number(b) + " B";
}

QHash<int, QByteArray> TorrentSession::roleNames() const {
    return {{NameRole, "name"}, {SizeRole, "size"}, {ProgressRole, "progress"}, {StatusRole, "status"},
            {DownRole, "down"}, {UpRole, "up"}, {SeedsRole, "seeds"}, {EtaRole, "eta"},
            {PausedRole, "paused"}, {CategoryRole, "category"}, {ActiveRole, "active"},
            {CompletedRole, "completed"}};
}

QVariant TorrentSession::data(const QModelIndex &idx, int role) const {
    if (!idx.isValid() || idx.row() >= rows_.size()) return {};
    const Row &r = rows_[idx.row()];
    switch (role) {
    case NameRole: return r.name;
    case SizeRole: return fmt(r.size);
    case ProgressRole: return r.progress;
    case StatusRole: return r.status;
    case DownRole: return r.down ? fmt(r.down) + "/s" : "-";
    case UpRole: return r.up ? fmt(r.up) + "/s" : "-";
    case SeedsRole: return r.seeds;
    case PausedRole: return r.paused;
    case CategoryRole: return r.category;
    case ActiveRole: return r.active;
    case CompletedRole: return r.completed;
    case EtaRole:
        if (r.eta < 0) return QString::fromUtf8("\xE2\x88\x9E");
        if (r.eta > 86400) return ">1d";
        if (r.eta > 3600) return QString("%1h %2m").arg(r.eta / 3600).arg(r.eta % 3600 / 60);
        if (r.eta > 60) return QString("%1m %2s").arg(r.eta / 60).arg(r.eta % 60);
        return QString("%1s").arg(r.eta);
    }
    return {};
}

void TorrentSession::addMagnet(const QString &uri, const QString &cat) {
    lt::error_code ec;
    lt::add_torrent_params p = lt::parse_magnet_uri(uri.trimmed().toStdString(), ec);
    if (ec) return;
    p.save_path = cfg_["savePath"].toString().toStdString();
    if (!cat.isEmpty()) cats_[hex(p.info_hashes.get_best())] = cat;
    ses_.add_torrent(p, ec);
}

void TorrentSession::addFile(const QUrl &file) {
    try {
        lt::add_torrent_params p = lt::load_torrent_file(file.toLocalFile().toStdString());
        p.save_path = cfg_["savePath"].toString().toStdString();
        lt::error_code ec;
        ses_.add_torrent(p, ec);
    } catch (...) {}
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
    cats_.remove(rows_[i].hash);
    ses_.remove_torrent(rows_[i].h);  // keeps files on disk
}
void TorrentSession::addCategory(const QString &n) {
    QString t = n.trimmed();
    if (t.isEmpty() || catList_.contains(t)) return;
    catList_ << t; emit categoriesChanged(); save();
}
void TorrentSession::setCategory(int i, const QString &n) {
    if (i < 0 || i >= rows_.size()) return;
    if (n.isEmpty()) cats_.remove(rows_[i].hash); else cats_[rows_[i].hash] = n;
}

void TorrentSession::applySettings(const QVariantMap &c) {
    QSettings q("Torrix", "Torrix");
    for (auto it = c.begin(); it != c.end(); ++it) {
        if (!cfg_.contains(it.key())) continue;
        QVariant v = it.value(); v.convert(cfg_[it.key()].userType());
        cfg_[it.key()] = v; q.setValue("cfg/" + it.key(), v);
    }
    ses_.apply_settings(makePack(cfg_));
}

QVariantList TorrentSession::details(int i, const QString &kind) {
    QVariantList out;
    if (i < 0 || i >= rows_.size() || !rows_[i].h.is_valid()) return out;
    lt::torrent_handle &h = rows_[i].h;
    auto row = [&](QString a, QString b = {}, QString c = {}, QString d = {}) {
        out.append(QVariantMap{{"a", a}, {"b", b}, {"c", c}, {"d", d}});
    };
    if (kind == "General") {
        lt::torrent_status st = h.status();
        row("Save path", QString::fromStdString(st.save_path));
        row("Downloaded", fmt(st.all_time_download));
        row("Uploaded", fmt(st.all_time_upload));
        row("Share ratio", QString::number(st.all_time_download ? double(st.all_time_upload) / st.all_time_download : 0, 'f', 2));
        row("Peers / seeds", QString("%1 / %2").arg(st.num_peers).arg(st.num_seeds));
        row("Added", QDateTime::fromSecsSinceEpoch(st.added_time).toString());
        row("Info hash", rows_[i].hash);
    } else if (kind == "Trackers") {
        for (const auto &t : h.trackers()) row(QString::fromStdString(t.url));
    } else if (kind == "Peers") {
        std::vector<lt::peer_info> ps; h.get_peer_info(ps);
        for (const auto &p : ps)
            row(QString::fromStdString(p.ip.address().to_string()), QString::fromStdString(p.client),
                QString::number(int(p.progress * 100)) + "%", fmt(p.down_speed) + "/s");
    } else if (kind == "Content") {
        auto ti = h.torrent_file();
        if (ti) {
            std::vector<std::int64_t> fp; h.file_progress(fp);
            const lt::file_storage &fs = ti->files();
            for (int k = 0; k < fs.num_files(); ++k) {
                lt::file_index_t fi(k);
                qint64 sz = fs.file_size(fi);
                row(QString::fromStdString(fs.file_path(fi)), fmt(sz),
                    (sz && k < (int)fp.size()) ? QString::number(int(100.0 * fp[k] / sz)) + "%" : "");
            }
        }
    }
    return out;
}

void TorrentSession::save() {
    if (!polled_) return;
    QJsonArray a;
    for (const Row &r : rows_) {
        if (!r.h.is_valid()) continue;
        a.append(QJsonObject{{"uri", QString::fromStdString(lt::make_magnet_uri(r.h))},
                             {"cat", r.category}, {"paused", r.paused}});
    }
    QSettings q("Torrix", "Torrix");
    q.setValue("torrents", QString::fromUtf8(QJsonDocument(a).toJson(QJsonDocument::Compact)));
    q.setValue("categories", catList_);
}

void TorrentSession::restore() {
    QSettings q("Torrix", "Torrix");
    catList_ = q.value("categories").toStringList();
    const auto arr = QJsonDocument::fromJson(q.value("torrents").toString().toUtf8()).array();
    for (const auto &v : arr) {
        QJsonObject o = v.toObject();
        lt::error_code ec;
        lt::add_torrent_params p = lt::parse_magnet_uri(o["uri"].toString().toStdString(), ec);
        if (ec) continue;
        p.save_path = cfg_["savePath"].toString().toStdString();
        if (o["paused"].toBool()) { p.flags &= ~lt::torrent_flags::auto_managed; p.flags |= lt::torrent_flags::paused; }
        if (!o["cat"].toString().isEmpty()) cats_[hex(p.info_hashes.get_best())] = o["cat"].toString();
        ses_.add_torrent(p, ec);
    }
    polled_ = arr.isEmpty();  // don't overwrite saved list before it has been reloaded
}

void TorrentSession::poll() {
    std::vector<lt::alert *> alerts;
    ses_.pop_alerts(&alerts);
    std::vector<lt::torrent_handle> hs = ses_.get_torrents();

    for (int i = rows_.size() - 1; i >= 0; --i) {
        bool alive = std::any_of(hs.begin(), hs.end(), [&](const lt::torrent_handle &h) { return h == rows_[i].h; });
        if (!alive) { beginRemoveRows({}, i, i); rows_.remove(i); endRemoveRows(); }
    }
    down_ = up_ = 0;
    QVariantMap cnt;
    auto bump = [&](const QString &k) { cnt[k] = cnt.value(k).toInt() + 1; };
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
        r.hash = hex(st.info_hashes.get_best());
        r.category = cats_.value(r.hash);
        r.name = QString::fromStdString(st.name);
        r.size = st.total_wanted;
        r.progress = st.progress;
        r.down = st.download_payload_rate;
        r.up = st.upload_payload_rate;
        r.seeds = st.num_seeds;
        r.paused = bool(st.flags & lt::torrent_flags::paused);
        r.completed = st.total_wanted > 0 && st.total_wanted_done >= st.total_wanted;
        r.active = r.down > 0 || r.up > 0;
        r.eta = r.down > 0 ? (st.total_wanted - st.total_wanted_done) / r.down : -1;
        if (st.errc) r.status = "Error";
        else if (r.paused) r.status = "Paused";
        else switch (st.state) {
            case lt::torrent_status::downloading_metadata: r.status = "Fetching metadata"; break;
            case lt::torrent_status::downloading: r.status = "Downloading"; break;
            case lt::torrent_status::finished:
            case lt::torrent_status::seeding: r.status = "Seeding"; break;
            default: r.status = "Checking"; break;
        }
        down_ += r.down; up_ += r.up;
        bump("all");
        if (r.status == "Downloading") bump("downloading");
        if (r.status == "Seeding") bump("seeding");
        if (r.completed) bump("completed");
        if (r.paused) bump("paused");
        if (r.active) bump("active");
        if (r.status == "Error") bump("errored");
        bump("c:" + r.category);
    }
    if (!rows_.isEmpty()) emit dataChanged(index(0), index(rows_.size() - 1));
    if (cnt != counts_) { counts_ = cnt; emit countsChanged(); }
    emit ratesChanged();
    if (!rows_.isEmpty()) polled_ = true;
    if (++tick_ % 20 == 0) save();
}
