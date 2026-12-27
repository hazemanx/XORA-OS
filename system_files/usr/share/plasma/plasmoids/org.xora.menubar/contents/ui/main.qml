// XORA menu bar, left side: the app in front, in bold, like the Mac
// ("Files", "Browser"). Its own menus follow, shown by the app-menu widget
// next to this one. With no app in front (the desktop), this shows the
// desktop's menus instead (titled "Files"), the way Finder's are always
// there on a Mac:
// File, Edit, View, Go, Window, Help.
// Apps that keep their menus to themselves (Office, Mail) get two plain ones,
// File and Window, so the bar is never empty and every app closes, zooms and
// moves the same way.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support
import org.kde.taskmanager as TaskManager
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root
    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    preferredRepresentation: fullRepresentation

    TaskManager.TasksModel {
        id: tasks
        filterByVirtualDesktop: true
        filterByActivity: true
    }
    readonly property bool appInFront: tasks.activeTask.valid
    readonly property string appName: appInFront
        ? (tasks.data(tasks.activeTask, TaskManager.AbstractTasksModel.AppName)
           || tasks.data(tasks.activeTask, Qt.DisplayRole) || "") : "Files"

    // Does the app in front hand its menus to the top bar?
    readonly property bool ownMenus: appInFront
        && !!tasks.data(tasks.activeTask, TaskManager.AbstractTasksModel.ApplicationMenuObjectPath)
    function win(what) { if (tasks.activeTask.valid) tasks[what](tasks.activeTask) }

    P5Support.DataSource {
        id: shell
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => disconnectSource(source)
        function run(cmd) { connectSource(cmd) }
    }
    function files(where) { shell.run('dolphin --new-window "' + where + '"') }
    function shortcut(component, name) {
        shell.run("gdbus call --session --dest org.kde.kglobalaccel --object-path /component/"
                  + component + " --method org.kde.kglobalaccel.Component.invokeShortcut '" + name + "'")
    }

    component MenuTitle: PlasmaComponents3.ToolButton {
        property var menu
        flat: true
        font.weight: Font.Normal
        onClicked: menu.openRelative()
        down: pressed
    }

    fullRepresentation: RowLayout {
        spacing: 0

        PlasmaComponents3.Label {
            Layout.leftMargin: Kirigami.Units.smallSpacing
            Layout.rightMargin: Kirigami.Units.smallSpacing
            text: root.appName
            font.weight: Font.Bold
            elide: Text.ElideRight
            Layout.maximumWidth: Kirigami.Units.gridUnit * 10
            visible: text !== ""
        }

        // ---- Desktop menus (only when no app is in front) ----------------
        RowLayout {
            visible: !root.appInFront
            spacing: 0

            MenuTitle {
                id: fileBtn; text: "File"; menu: fileMenu
                PlasmaExtras.Menu {
                    id: fileMenu; visualParent: fileBtn
                    PlasmaExtras.MenuItem { text: "New Files Window"; icon: "window-new"; onClicked: root.files("$HOME") }
                    PlasmaExtras.MenuItem { text: "New Folder on Desktop"; icon: "folder-new"
                            onClicked: shell.run('d="$HOME/Desktop/untitled folder"; n=2; while [ -e "$d" ]; do d="$HOME/Desktop/untitled folder $n"; n=$((n+1)); done; mkdir -p "$d"') }
                    PlasmaExtras.MenuItem { separator: true }
                    PlasmaExtras.MenuItem { text: "Find…"; icon: "search"; onClicked: shell.run("krunner") }
                    PlasmaExtras.MenuItem { separator: true }
                    PlasmaExtras.MenuItem { text: "Recent Files"; icon: "document-open-recent"; onClicked: root.files("recentlyused:/files") }
                }
            }
            MenuTitle {
                id: editBtn; text: "Edit"; menu: editMenu
                PlasmaExtras.Menu {
                    id: editMenu; visualParent: editBtn
                    PlasmaExtras.MenuItem { text: "Clipboard History"; icon: "edit-paste"; onClicked: root.shortcut("plasmashell", "show-on-mouse-pos") }
                    PlasmaExtras.MenuItem { text: "Emoji & Symbols"; icon: "smiley"; onClicked: shell.run("plasma-emojier") }
                }
            }
            MenuTitle {
                id: viewBtn; text: "View"; menu: viewMenu
                PlasmaExtras.Menu {
                    id: viewMenu; visualParent: viewBtn
                    PlasmaExtras.MenuItem { text: "Show All Windows"; icon: "view-grid"; onClicked: root.shortcut("kwin", "Overview") }
                    PlasmaExtras.MenuItem { text: "Show Desktop"; icon: "user-desktop"; onClicked: root.shortcut("kwin", "Show Desktop") }
                    PlasmaExtras.MenuItem { separator: true }
                    PlasmaExtras.MenuItem { text: "Wallpaper and Desktop…"; icon: "preferences-desktop-wallpaper"; onClicked: shell.run("systemsettings kcm_wallpaper") }
                }
            }
            MenuTitle {
                id: goBtn; text: "Go"; menu: goMenu
                PlasmaExtras.Menu {
                    id: goMenu; visualParent: goBtn
                    PlasmaExtras.MenuItem { text: "Home"; icon: "user-home"; onClicked: root.files("$HOME") }
                    PlasmaExtras.MenuItem { text: "Desktop"; icon: "user-desktop"; onClicked: root.files("$HOME/Desktop") }
                    PlasmaExtras.MenuItem { text: "Documents"; icon: "folder-documents"; onClicked: root.files("$HOME/Documents") }
                    PlasmaExtras.MenuItem { text: "Downloads"; icon: "folder-download"; onClicked: root.files("$HOME/Downloads") }
                    PlasmaExtras.MenuItem { text: "Pictures"; icon: "folder-pictures"; onClicked: root.files("$HOME/Pictures") }
                    PlasmaExtras.MenuItem { text: "Music"; icon: "folder-music"; onClicked: root.files("$HOME/Music") }
                    PlasmaExtras.MenuItem { separator: true }
                    PlasmaExtras.MenuItem { text: "Applications"; icon: "view-app-grid"; onClicked: root.shortcut("plasmashell", "activate application launcher") }
                    PlasmaExtras.MenuItem { text: "Phone Backup"; icon: "smartphone"; onClicked: shell.run("/usr/libexec/xora/xora-hub phone") }
                    PlasmaExtras.MenuItem { text: "Nearby"; icon: "file:///usr/share/xora/nearby.svg"; onClicked: shell.run("/usr/libexec/xora/xora-hub nearby") }
                    PlasmaExtras.MenuItem { text: "Network"; icon: "network-workgroup"; onClicked: root.files("remote:/") }
                    PlasmaExtras.MenuItem { text: "Trash"; icon: "user-trash"; onClicked: root.files("trash:/") }
                }
            }
            MenuTitle {
                id: windowBtn; text: "Window"; menu: windowMenu
                PlasmaExtras.Menu {
                    id: windowMenu; visualParent: windowBtn
                    PlasmaExtras.MenuItem { text: "Show All Windows"; icon: "view-grid"; onClicked: root.shortcut("kwin", "Overview") }
                    PlasmaExtras.MenuItem { text: "Switch Between Apps"; icon: "window-duplicate"; onClicked: root.shortcut("kwin", "Walk Through Windows") }
                }
            }
            MenuTitle {
                id: helpBtn; text: "Help"; menu: helpMenu
                PlasmaExtras.Menu {
                    id: helpMenu; visualParent: helpBtn
                    PlasmaExtras.MenuItem { text: "Keyboard Shortcuts"; icon: "input-keyboard"; onClicked: shell.run("systemsettings kcm_keys") }
                    PlasmaExtras.MenuItem { text: "About This Computer"; icon: "computer"; onClicked: shell.run("kinfocenter") }
                    PlasmaExtras.MenuItem { text: "Software Update…"; icon: "system-software-update"; onClicked: shell.run("/usr/libexec/xora/xora-hub update") }
                    PlasmaExtras.MenuItem { text: "Backups…"; icon: "drive-harddisk"; onClicked: shell.run("/usr/libexec/xora/xora-hub backups") }
                    PlasmaExtras.MenuItem { text: "Get Apps…"; icon: "org.kde.discover"; onClicked: shell.run("/usr/libexec/xora/xora-hub apps") }
                }
            }
        }

        // ---- Plain menus for apps that keep theirs inside the window -------
        RowLayout {
            visible: root.appInFront && !root.ownMenus
            spacing: 0
            MenuTitle {
                id: appFileBtn; text: "File"; menu: appFileMenu
                PlasmaExtras.Menu {
                    id: appFileMenu; visualParent: appFileBtn
                    PlasmaExtras.MenuItem { text: "New Window"; icon: "window-new"; onClicked: root.win("requestNewInstance") }
                    PlasmaExtras.MenuItem { text: "Open a File…"; icon: "document-open"; onClicked: root.files("$HOME/Documents") }
                    PlasmaExtras.MenuItem { separator: true }
                    PlasmaExtras.MenuItem { text: "Close Window"; icon: "window-close"; onClicked: root.win("requestClose") }
                }
            }
            MenuTitle {
                id: appWindowBtn; text: "Window"; menu: appWindowMenu
                PlasmaExtras.Menu {
                    id: appWindowMenu; visualParent: appWindowBtn
                    PlasmaExtras.MenuItem { text: "Minimize"; icon: "window-minimize"; onClicked: root.win("requestToggleMinimized") }
                    PlasmaExtras.MenuItem { text: "Zoom"; icon: "window-maximize"; onClicked: root.win("requestToggleMaximized") }
                    PlasmaExtras.MenuItem { text: "Full Screen"; icon: "view-fullscreen"; onClicked: root.win("requestToggleFullScreen") }
                    PlasmaExtras.MenuItem { separator: true }
                    PlasmaExtras.MenuItem { text: "Left Half"; icon: "view-split-left-right"; onClicked: root.shortcut("kwin", "Window Quick Tile Left") }
                    PlasmaExtras.MenuItem { text: "Right Half"; icon: "view-split-left-right"; onClicked: root.shortcut("kwin", "Window Quick Tile Right") }
                    PlasmaExtras.MenuItem { separator: true }
                    PlasmaExtras.MenuItem { text: "Show All Windows"; icon: "view-grid"; onClicked: root.shortcut("kwin", "Overview") }
                }
            }
        }
    }
}
