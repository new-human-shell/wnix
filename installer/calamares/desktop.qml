import io.calamares.core
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

PageFrame {
    id: page
    title: "What desktop do you want?"

    readonly property var desktops: [
        { value: "cinnamon", name: "Cinnamon", detail: "A familiar desktop with a panel, menu, and windows." },
        { value: "yhwh-cinnamon", name: "YHWH Cinnamon", detail: "YHWH in the Cinnamon desktop, with YHWH Nemo for files." },
        { value: "plasma", name: "KDE Plasma 6", detail: "A configurable KDE desktop, also used on this live ISO." },
        { value: "gnome", name: "GNOME", detail: "A workspace-first desktop with the Activities overview." },
        { value: "xfce", name: "Xfce", detail: "A lightweight desktop with traditional panels." },
        { value: "none", name: "Console only", detail: "A text login. Just you and the blinking cursor." }
    ]

    function onLeave() {
        Global.insert("wnix_desktop", page.desktops[picker.currentIndex].value)
    }

    ComboBox {
        id: picker
        Layout.fillWidth: true
        textRole: "name"
        model: page.desktops
        currentIndex: 0
    }

    Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: picker.currentIndex < 0 ? "" : page.desktops[picker.currentIndex].detail
    }

    Item { Layout.fillHeight: true }
}
