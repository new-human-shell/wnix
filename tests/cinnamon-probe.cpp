// Exercise a real Qt clipboard consumer and report leaked Escape presses.
#include <QApplication>
#include <QClipboard>
#include <QImage>
#include <QKeyEvent>
#include <QWidget>
#include <cstdio>

class Probe : public QWidget {
    void keyPressEvent(QKeyEvent *key) override {
        if (key->key() == Qt::Key_Escape) {
            std::puts("Escape delivered to application");
            std::fflush(stdout);
        }
    }
};

int main(int argc, char **argv) {
    QApplication app(argc, argv);
    if (argc < 2) {
        const QImage image = app.clipboard()->image();
        std::printf("%dx%d\n", image.width(), image.height());
        return image.isNull();
    }
    Probe window;
    window.setWindowTitle(argv[1]);
    window.resize(600, 300);
    window.show();
    return app.exec();
}
