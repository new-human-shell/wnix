import io.calamares.core
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Page {
    width: parent.width
    height: parent.height

    function onLeave() {
        Global.insert("wnixRepositoryURL", useRepo.checked ? repoURL.text.trim() : "")
        Global.insert("wnixRepositoryPath", useRepo.checked ? repoPath.text.trim() : "")
    }

    ColumnLayout {
        width: parent.width
        spacing: 10

        CheckBox {
            id: useRepo
            text: qsTr("Clone a GitHub repository for my Nix configuration")
        }

        Label { text: qsTr("GitHub URL"); enabled: useRepo.checked }
        TextField {
            id: repoURL
            enabled: useRepo.checked
            Layout.fillWidth: true
            placeholderText: "https://github.com/owner/repository"
        }

        Label { text: qsTr("Path inside the installed system"); enabled: useRepo.checked }
        TextField {
            id: repoPath
            enabled: useRepo.checked
            Layout.fillWidth: true
            placeholderText: "/home/username/nix"
            text: "/home/" + (Global.value("username") || "username") + "/nix"
        }

        Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: qsTr("Ark installs the configuration you choose in this wizard. It clones your repository to the path above so you can use it for later rebuilds.")
        }
    }
}
