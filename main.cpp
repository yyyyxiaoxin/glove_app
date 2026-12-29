#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#ifdef Q_OS_ANDROID
#include <QJniObject>
#include <QQuickWindow>

static void updateSystemBars(const QColor &background)
{
    const auto context = QNativeInterface::QAndroidApplication::context();
    QJniObject::callStaticMethod<void>("org/example/handpose/GloveActivity",
                                       "updateSystemBars", "(Landroid/content/Context;IZ)V",
                                       context.object(), jint(background.rgba()),
                                       jboolean(background.lightnessF() > 0.5));
}
#endif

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
    if (auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().value(0))) {
        updateSystemBars(window->color());
        QObject::connect(window, &QQuickWindow::colorChanged, window, &updateSystemBars);
    }
#else
    engine.loadFromModule("first_try", "Main");
#endif

    return QGuiApplication::exec();
}
