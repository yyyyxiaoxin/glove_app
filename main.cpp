#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("HandPose"));
#ifdef Q_OS_WIN
    app.setWindowIcon(QIcon(QStringLiteral(":/assets/hand-pose.ico")));
#endif

    QQmlApplicationEngine engine;
    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreationFailed,
        &app,
        []() { QCoreApplication::exit(-1); },
        Qt::QueuedConnection);
#ifdef Q_OS_WIN
    engine.loadFromModule("first_try",
                          app.arguments().contains(QStringLiteral("--camera"))
                              ? "Main" : "GloveDashboard");
#elif defined(Q_OS_ANDROID)
    engine.loadFromModule("first_try", "GloveAndroid");
#else
    engine.loadFromModule("first_try", "Main");
#endif

    return QGuiApplication::exec();
}
