#include <QApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include "TorrentSession.h"

int main(int argc, char *argv[]) {
    QApplication app(argc, argv);
    app.setApplicationName("Torrix");
    QQuickStyle::setStyle("Basic");
    TorrentSession session;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("ses", &session);
    engine.load(QUrl("qrc:/Main.qml"));
    if (engine.rootObjects().isEmpty()) return 1;
    return app.exec();
}
