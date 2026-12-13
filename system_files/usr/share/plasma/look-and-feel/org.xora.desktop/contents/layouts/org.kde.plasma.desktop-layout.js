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
    // Clock card
    var bigClock = home.addWidget("org.kde.plasma.digitalclock", gu * 2.5, gu * 6, gu * 24, gu * 8);
    bigClock.currentConfigGroup = ["Appearance"];
    bigClock.writeConfig("showDate", "true");
    bigClock.writeConfig("dateDisplayFormat", "AboveTime");
    bigClock.writeConfig("dateFormat", "custom");
    bigClock.writeConfig("customDateFormat", "dddd, MMMM d");
    // Phone card (KDE Connect: clipboard, send file, find phone)
    home.addWidget("org.kde.kdeconnect", gu * 2.5, gu * 15.5, gu * 24, gu * 14);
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
bar.addWidget("org.kde.plasma.appmenu");
bar.addWidget("org.kde.plasma.panelspacer");
bar.addWidget("org.kde.plasma.systemtray");
var clock = bar.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("showDate", "true");
clock.writeConfig("dateDisplayFormat", "BesideTime");
clock.writeConfig("dateFormat", "custom");
clock.writeConfig("customDateFormat", "ddd MMM d");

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
