import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.kicker as Kicker

// PlasmoidItem is the root QML container for a KDE Plasma widget (plasmoid).
// In Plasma 6, this object is the primary bridge between KDE's C++ shell
// (plasmashell) and our custom user interface.
PlasmoidItem {
    id: root

    // Plasmoid.icon sets the icon displayed on the desktop panel when the widget is closed.
    // It reads from our configuration value 'menuIcon' (declared in main.xml).
    Plasmoid.icon: Plasmoid.configuration.menuIcon

    // Plasmoid.title sets the tooltip/name shown when hovering the panel icon.
    Plasmoid.title: i18n("Start")

    // Plasmoid.backgroundHints controls how Plasma paints the window frame around our widget.
    // We set this to NoBackground so that Plasma does NOT draw a standard window border
    // or shadow box around the full-screen Start screen.
    // FullRepresentation.qml paints its own full-screen backdrop instead.
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    // switchWidth and switchHeight define the threshold size:
    // If the widget's allocated space is smaller than these values, Plasma shows the
    // compact representation (the panel icon). If larger, it shows the full representation.
    switchWidth: Kirigami.Units.gridUnit * 12
    switchHeight: Kirigami.Units.gridUnit * 12

    // Automatically close the Start screen when the user clicks outside or focuses another window.
    hideOnWindowDeactivate: true

    // Built-in Plasma 6 property: clicking the panel icon toggles the 'expanded' state (open/close).
    activationTogglesExpanded: true

    // Qt Model Roles:
    // In Qt/QML, data models provide roles (data columns). Kicker's C++ RootModel exposes
    // custom roles beyond standard Qt.DisplayRole (name) and Qt.DecorationRole (icon).
    readonly property int descriptionRole: Qt.UserRole + 1
    readonly property int urlRole: Qt.UserRole + 10

    // Cached application data:
    // Parsing thousands of desktop applications from disk can cause noticeable lag.
    // By keeping these lists in main.qml (which lives for the entire desktop session),
    // we only parse and sort installed apps ONCE, rather than re-sorting every time
    // the Start screen is opened.
    property var flatApps: []           // Flat list of every installed app object
    property var allRowsByName: []      // Alphabetically grouped rows (A, B, C...) for "All Apps"
    property var allRowsByCategory: []  // Category grouped rows (Graphics, Internet...)
    property bool appsLoaded: false     // Flag indicating whether the initial cache is ready

    // Kicker.RootModel is KDE's high-performance C++ application indexer.
    // It reads system .desktop files, monitors file changes, and handles app launching.
    Kicker.RootModel {
        id: appsModel
        flat: true             // Flatten categories into one queryable model
        sorted: true           // Keep items alphabetically sorted in C++
        showAllApps: false
        showRecentApps: false
        showRecentDocs: false
        showSeparators: false
        autoPopulate: true     // Automatically scan system application directories
        appNameFormat: Plasmoid.configuration.appNameFormat
        appletInterface: plasmoid
    }

    // Helper: extracts a single application entry from the Kicker model into a clean JavaScript object.
    function parseLeaf(model, i, categoryName) {
        const idx = model.index(i, 0);
        return {
            name: model.data(idx, Qt.DisplayRole) || "",
            description: model.data(idx, descriptionRole) || "",
            icon: model.data(idx, Qt.DecorationRole) || "",
            url: String(model.data(idx, urlRole) || ""),
            category: categoryName || i18n("Other"),
            parentModel: model,
            indexInParent: i
        };
    }

    // Helper: recursively scans the Kicker hierarchy to collect all installed leaf applications.
    function collectApps(model, into, categoryName) {
        if (!model) return;
        for (let i = 0; i < model.count; i++) {
            const sub = model.modelForRow(i);
            if (sub && sub.hasChildren) {
                const label = categoryName !== undefined
                    ? categoryName
                    : model.data(model.index(i, 0), Qt.DisplayRole);
                // Exclude system power/session controls (Lock, Logout, Shutdown) from the app list
                if (categoryName === undefined && /power|session/i.test(label || "")) {
                    continue;
                }
                collectApps(sub, into, label);
            } else {
                into.push(parseLeaf(model, i, categoryName));
            }
        }
    }

    // Rebuilds and pre-sorts flatApps, allRowsByName, and allRowsByCategory.
    function rebuildFlatApps() {
        const result = [];
        collectApps(appsModel, result);

        // Deduplicate applications that appear in multiple categories
        const seen = {};
        const deduped = [];
        for (const app of result) {
            if (!app.url || seen[app.url]) continue;
            seen[app.url] = true;
            deduped.push(app);
        }
        root.flatApps = deduped;

        // 1. Pre-build Alphabetical rows (with section headers 'A', 'B', 'C'...)
        const arrByName = deduped.map(a => {
            const first = (a.name || "?").trim().charAt(0).toUpperCase();
            const letter = /[A-Z]/.test(first) ? first : "#";
            return Object.assign({}, a, { groupLabel: letter });
        });
        arrByName.sort((x, y) => (x.name || "").localeCompare(y.name || ""));

        const byNameRows = [];
        let lastLetter = null;
        for (const app of arrByName) {
            if (app.groupLabel !== lastLetter) {
                byNameRows.push({ isHeader: true, label: app.groupLabel });
                lastLetter = app.groupLabel;
            }
            byNameRows.push({ isHeader: false, app: app });
        }
        root.allRowsByName = byNameRows;

        // 2. Pre-build Category rows (with headers "Development", "Internet", etc.)
        const groups = {};
        for (const a of deduped) {
            const cat = a.category || i18n("Other");
            if (!groups[cat]) groups[cat] = [];
            groups[cat].push(a);
        }
        const categories = Object.keys(groups).sort((x, y) => x.localeCompare(y));
        const byCatRows = [];
        for (const cat of categories) {
            const items = groups[cat].slice().sort((x, y) => (x.name || "").localeCompare(y.name || ""));
            byCatRows.push({ isHeader: true, label: cat });
            for (const app of items) byCatRows.push({ isHeader: false, app: app });
        }
        root.allRowsByCategory = byCatRows;
        root.appsLoaded = true;
    }

    // Ensures apps are loaded into memory before showing the full view.
    function ensureAppsLoaded() {
        if (!root.appsLoaded || root.flatApps.length === 0) {
            root.rebuildFlatApps();
        }
    }

    // Debounce timer: when the system updates desktop files, appsModel fires multiple
    // count change signals in rapid succession. The timer waits 300ms before rebuilding once.
    Timer {
        id: rebuildTimer
        interval: 300
        repeat: false
        onTriggered: root.rebuildFlatApps()
    }

    // Watch for model updates from Kicker
    Connections {
        target: appsModel
        function onCountChanged() {
            rebuildTimer.restart();
        }
    }

    // Bugfix: In QML, property-changed signals (like onExpandedChanged) take 0 arguments (void).
    // Declaring 'function(expanded)' resulted in 'expanded' being undefined.
    // We check root.expanded directly to reliably trigger loading when opened.
    onExpandedChanged: {
        if (root.expanded) {
            root.ensureAppsLoaded();
        }
    }

    Component.onCompleted: {
        rebuildTimer.restart();
    }

    // compactRepresentation is displayed inside the panel (taskbar).
    // We pass 'plasmoidItem: root' so the panel icon can toggle root.expanded directly.
    compactRepresentation: CompactRepresentation {
        plasmoidItem: root
    }

    // fullRepresentation is the full-screen Windows 8 Start Screen popup.
    fullRepresentation: FullRepresentation {
        plasmoidItem: root
        launcherModel: appsModel
        flatApps: root.flatApps
        allRowsByName: root.allRowsByName
        allRowsByCategory: root.allRowsByCategory
        appsLoaded: root.appsLoaded
    }
}
