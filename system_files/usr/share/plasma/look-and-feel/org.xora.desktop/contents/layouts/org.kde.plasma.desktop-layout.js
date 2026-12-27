// XORA OS first-login desktop, laid out after the XORA desktop mockup.
// Runs once for each new user.

var gu = gridUnit;

// Desktop: XORA wallpaper, files and folders lined up on the right,
// widgets down the left side.
var all = desktops();
for (var i = 0; i < all.length; i++) {
    var d = all[i];
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    d.writeConfig("Image", "file:///usr/share/wallpapers/XORA/");
    d.currentConfigGroup = ["General"];
    d.writeConfig("alignment", 1);   // right side
    d.writeConfig("arrangement", 1); // top to bottom
}
var home = all[0];
if (home) {
    // XORA cards down the left: clock, now playing, phone.
    home.addWidget("org.xora.clock", gu * 2.5, gu * 5, gu * 20, gu * 8.5);
    // One even gap between cards. The phone card comes back as a XORA card;
    // the stock KDE Connect widget clashed with the rest, so it is off for now.
    home.addWidget("org.xora.nowplaying", gu * 2.5, gu * 15.2, gu * 20, gu * 9);
}

// Top bar: XORA wordmark (opens the menu), the app's own menus,
// then status icons and the date and time on the right.
var bar = new Panel;
bar.location = "top";
bar.height = Math.round(gu * 1.6);
bar.floating = false;
var menu = bar.addWidget("org.kde.plasma.kickoff");
menu.currentConfigGroup = ["General"];
menu.writeConfig("icon", "/usr/share/xora/blank.svg");
menu.writeConfig("menuLabel", "XORA");
// The app in front, in bold, then its menus; the desktop's own menus when
// no app is in front (like Finder's on the Mac).
bar.addWidget("org.xora.menubar");
bar.addWidget("org.kde.plasma.appmenu");
bar.addWidget("org.kde.plasma.panelspacer");
// Arrow that tucks the icons to its right away (and back). Control Center
// and the clock always stay.
bar.addWidget("org.xora.tuck");
// Phone: pair a phone like a car, then backups, texts and mirroring.
bar.addWidget("org.xora.phone");
// Capture: Screenshot, Record Screen, Clip. Super+Shift+5 opens it, like the
// Mac (the widget sets its own shortcut the first time it loads).
bar.addWidget("org.xora.capture");
// Notifications live behind the clock, so their own icon stays out of sight
// (it still shows the pop-ups).
var tray = bar.addWidget("org.kde.plasma.systemtray");
var trayBox = desktopById(tray.readConfig("SystrayContainmentId"));
if (trayBox) {
    trayBox.currentConfigGroup = ["General"];
    trayBox.writeConfig("hiddenItems", ["org.kde.plasma.notifications"]);
}
// Control Center: Wi-Fi, Bluetooth, Do Not Disturb, brightness, sound
// (Super+A, like Quick Settings on Windows).
bar.addWidget("org.xora.controlcenter");
// Clock. Click for Notification Center: notifications, weather, calendar
// (Super+N).
bar.addWidget("org.xora.today");

// Dock: centered, floating, sized to its icons, always visible (like a Mac).
// Messages, Browser, Files, then a divider and the app grid.
// Music joins when XORA Music ships.
var dock = new Panel;
dock.location = "bottom";
dock.height = Math.round(gu * 4);
dock.lengthMode = "fit";
dock.alignment = "center";
dock.floating = true;
dock.hiding = "none";
var tasks = dock.addWidget("org.kde.plasma.icontasks");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", [
    "applications:org.kde.kdeconnect.sms.desktop",
    "preferred://browser",
    "preferred://filemanager"
]);
tasks.writeConfig("showOnlyCurrentDesktop", "false");
tasks.writeConfig("indicateAudioStreams", "true");
dock.addWidget("org.kde.plasma.marginsseparator");
var grid = dock.addWidget("org.kde.plasma.kickerdash");
grid.currentConfigGroup = ["General"];
grid.writeConfig("useCustomButtonImage", "true");
grid.writeConfig("customButtonImage", "/usr/share/icons/XORA/scalable/apps/xora-apps.svg");

// Lock the layout so right-click menus stay short; Edit Mode still unlocks it.
locked = true;
