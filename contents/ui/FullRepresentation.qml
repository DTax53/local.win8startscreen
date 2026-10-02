/*
 * FullRepresentation.qml
 * ─────────────────────────────────────────────────────────────────────────────
 * This is the "expanded" view of the plasmoid — the full-screen Start Menu that
 * appears when the user clicks the taskbar icon.
 *
 * It contains:
 *   • A group-based tile grid  (think: the Windows 8 Start Screen tiles)
 *   • A header bar             (search field, user avatar, session menu)
 *   • An "All Apps" list view  (AllProgramsView component)
 *   • A "Pin Apps" side drawer (puller drawer)
 *   • Background layers        (solid colour, translucency, or an image)
 *
 * QML CONCEPT — Item:
 *   `Item` is the most basic invisible building block in QML.  It has a
 *   position (x, y) and a size (width, height) but draws nothing by itself.
 *   We use it here as the root container so we have full control over what
 *   gets drawn inside.
 */

// ─── Imports ────────────────────────────────────────────────────────────────
// Each `import` line brings in a module full of QML types we can use.
import QtQuick                              // Core QML types: Item, Rectangle, MouseArea, etc.
import QtQuick.Layouts                      // Layout helpers: ColumnLayout, RowLayout, etc.
import QtQuick.Window                       // Screen object (gives us Screen.width / Screen.height)
import org.kde.plasma.plasmoid              // Plasmoid object (our plasmoid's own configuration & APIs)
import org.kde.plasma.components as PlasmaComponents3  // KDE Plasma UI controls (buttons, menus, labels…)
import org.kde.kirigami as Kirigami         // Kirigami design system (spacing constants, icons, headings…)
import org.kde.kirigamiaddons.components as KirigamiAddons  // Extra Kirigami components (Avatar widget)
import org.kde.coreaddons as KCoreAddons    // KDE core utilities (KUser = current logged-in user info)
import org.kde.plasma.private.sessions as Sessions  // Session management (lock, logout, shutdown…)

// ─── Root element ────────────────────────────────────────────────────────────
Item {
    id: fullRep  // Every QML element can have an `id`. This lets other parts of the file refer to
                 // this specific Item by writing `fullRep.someProperty`.

    // ── Properties passed in from main.qml ──────────────────────────────────
    // `property var` declares a generic variable.  `var` can hold anything:
    // a number, a string, an array, an object, null, etc.
    //
    // These four are set by the parent (main.qml) so this component doesn't
    // need to load apps itself — main.qml caches them and passes them in.
    property var plasmoidItem: null        // Reference to the PlasmoidItem in main.qml
    property var launcherModel             // The Kicker data model (raw app list from KDE)
    property var flatApps: []              // Flat array of all installed apps (see main.qml)
    property var allRowsByName: []         // Pre-built rows sorted A-Z for the All Apps view
    property var allRowsByCategory: []     // Pre-built rows sorted by category
    property bool appsLoaded: false        // True once the app list has finished loading

    // ── UI state flags ───────────────────────────────────────────────────────
    // `property bool` holds a true/false value.
    // These control which "screen" is visible: the tile grid, the All Apps list,
    // or the Pin Apps drawer.
    property bool showAllPrograms: false   // When true, the All Apps list covers the tile grid
    property bool showPuller: false        // When true, the side drawer slides in
    property string searchQuery: ""        // The current search text (shared with AllProgramsView)

    // ── Layout constraints — force true fullscreen ───────────────────────────
    // QML CONCEPT — Layout.* attached properties:
    //   When this Item is inside a parent that uses a Layout (like ColumnLayout),
    //   Layout.preferredWidth etc. tell the layout manager how big this item wants
    //   to be.  Setting min == max == Screen.width/height locks the size to exactly
    //   the screen dimensions so Plasma can't resize the popup window.
    Layout.preferredWidth: Screen.width
    Layout.preferredHeight: Screen.height
    Layout.minimumWidth: Screen.width
    Layout.maximumWidth: Screen.width
    Layout.minimumHeight: Screen.height
    Layout.maximumHeight: Screen.height

    // Give keyboard focus to this item when it becomes visible so keystrokes
    // are routed here first.
    focus: true

    // ── KUser — current user information ────────────────────────────────────
    // KCoreAddons.KUser reads the OS user database and exposes properties like
    // fullName, loginName, and faceIconUrl (the user's avatar photo).
    KCoreAddons.KUser {
        id: kuser
    }

    // ── SessionManagement — power actions ────────────────────────────────────
    // Exposes methods like .lock(), .requestLogout(), .suspend(), .requestReboot(),
    // .requestShutdown() and boolean flags like canLock, canLogout, etc.
    Sessions.SessionManagement {
        id: sessionManagement
    }

    // ── Connections — react to the popup opening/closing ─────────────────────
    // QML CONCEPT — Connections:
    //   `Connections` lets you listen for signals from *another* object.
    //   Here we listen to the PlasmoidItem (or the `root` object from main.qml)
    //   for the `expandedChanged` signal, which fires every time the Start Menu
    //   popup is opened or closed.
    Connections {
        // Target is the PlasmoidItem if available, otherwise the root Item from main.qml
        target: plasmoidItem || (typeof root !== "undefined" ? root : null)
        function onExpandedChanged() {
            // Read the current expanded state from whatever object we're connected to
            const isExp = plasmoidItem ? plasmoidItem.expanded : (typeof root !== "undefined" ? root.expanded : false);
            if (!isExp) {
                // Menu is closing → reset everything back to default state
                fullRep.showAllPrograms = false;
                fullRep.showPuller = false;
                fullRep.searchQuery = "";
            } else {
                // Menu is opening → grab keyboard focus so typing works immediately
                fullRep.forceActiveFocus();
            }
        }
    }

    // ── activateApp — launch an application ──────────────────────────────────
    // Called when the user clicks a tile or a row in All Apps.
    // `app` is an object like { name, icon, url, parentModel, indexInParent }.
    //
    // parentModel is the Kicker model that "owns" this app entry.
    // Calling parentModel.trigger(index, ...) tells KDE to actually launch it.
    function activateApp(app) {
        if (!app || !app.parentModel) return;     // Safety: ignore if app data is incomplete
        app.parentModel.trigger(app.indexInParent, "", null);  // Launch the app
        // Close the Start Menu popup after launching
        if (plasmoidItem) {
            plasmoidItem.expanded = false;
        } else if (typeof root !== "undefined" && root) {
            root.expanded = false;
        }
    }

    // ── "Just start typing" keyboard shortcut ────────────────────────────────
    // QML CONCEPT — Keys.onPressed:
    //   This handler fires for every key press while `fullRep` (or any child)
    //   has keyboard focus.  We use it to implement the Windows 8 behaviour of
    //   "just start typing to search" — any printable character that isn't
    //   already going to a text field gets redirected into the search box.
    Keys.onPressed: event => {
        if (fullRep.showAllPrograms) return;      // Don't intercept if All Apps is open (has its own search)
        if (searchField.activeFocus || (pullerDrawer.visible && pullerSearch.activeFocus)) return;  // Already typing somewhere
        if (event.text && event.text.length > 0 && /\S/.test(event.text)) {  // Non-whitespace character?
            searchField.forceActiveFocus();        // Move cursor to search box
            fullRep.searchQuery += event.text;     // Append the character to the query
            searchField.cursorPosition = searchField.text.length;  // Move caret to end
            event.accepted = true;                 // Tell Qt we handled this keypress (don't propagate further)
        }
    }

    // ── Classic Windows 8 colour palette ─────────────────────────────────────
    // QML CONCEPT — readonly property:
    //   `readonly` means this value is set once and never changes.  It's a
    //   performance hint and prevents accidental modification.
    //
    // This array of hex colour strings matches the original Windows 8 tile colours.
    // Used when tileColorMode === 1 in settings.
    readonly property var classicPalette: [
        "#2D89EF", "#2B5797", "#B91D47", "#E3A21A",
        "#603CBA", "#DA532C", "#01A4EF", "#00A300",
        "#7E3878", "#A05000", "#647687", "#EE1111"
    ]

    // QML CONCEPT — Component.onCompleted:
    //   This runs once, right after the QML engine has finished creating this
    //   component.  It's QML's equivalent of a constructor.
    Component.onCompleted: {
        fullRep.forceActiveFocus();  // Grab keyboard focus immediately when the menu opens
    }

    // =========================================================================
    // SECTION: Group Grid Geometry & State
    // =========================================================================
    //
    // The tile screen is divided into "groups" (like sections on the Windows 8
    // Start Screen).  Each group has a heading and contains tiles arranged in a
    // 2D column/row grid.
    //
    // Key measurements:
    //   cellSize    — how many pixels wide/tall one tile cell is
    //   cellSpacing — the gap between tiles (in pixels)
    //   unitStep    — one "grid step" = cellSize + cellSpacing
    //   groupHeaderHeight — height of the editable heading above each group
    //   groupGapX   — horizontal space between groups
    //   groupGapY   — vertical space between groups in the same column

    // These values come straight from the settings (Plasmoid.configuration).
    readonly property int cellSize: Plasmoid.configuration.tileSize
    readonly property int cellSpacing: Plasmoid.configuration.tileSpacing
    readonly property int unitStep: cellSize + cellSpacing
    readonly property int groupHeaderHeight: 38   // Pixels tall for the group name text field
    readonly property int groupGapX: 48           // Horizontal gap between groups in different columns
    readonly property int groupGapY: 32           // Vertical gap between groups stacked in the same column

    // How much vertical space is available for tiles (screen height minus the header bar).
    // Used to clamp tiles so they never get pushed off screen.
    readonly property int availableHeight: Math.max(300, tileScroll.height > 0 ? tileScroll.height : (Screen.height - 220))

    // ── maxAllowedTileRow — vertical screen-edge clamp ───────────────────────
    // Returns the maximum row index a tile of height `tileH` may occupy within
    // a group whose top-left Y pixel is `groupY`.
    //
    // Maths: we work out how many rows fit in the space below the group header,
    //        then subtract the tile's own height so the *bottom* of the tile
    //        never goes off screen.
    function maxAllowedTileRow(groupY, tileH) {
        const space = fullRep.availableHeight - groupY - groupHeaderHeight;
        return Math.max(0, Math.floor((space + fullRep.cellSpacing) / fullRep.unitStep) - tileH);
    }

    // ── Drag state ────────────────────────────────────────────────────────────
    // While the user is dragging a tile, we track:
    //   isDraggingTile    — is any tile being dragged right now?
    //   draggingTileInfo  — metadata about the tile being dragged (url, size, source group)
    //   currentDropTarget — where the tile would be dropped if the user let go now
    //                       (computed live by computeDropTarget)
    property bool isDraggingTile: false
    property var draggingTileInfo: null
    property var currentDropTarget: null

    // =========================================================================
    // SECTION: Groups Data Model
    // =========================================================================
    //
    // The layout is stored as a JSON string in Plasmoid.configuration.tileLayout.
    // The current format is an array of group objects:
    //
    //   [
    //     {
    //       id:    "group_abc",        // Unique string identifier for this group
    //       title: "My Apps",          // The editable heading text (may be empty)
    //       col:   0,                  // Which horizontal column this group sits in
    //       row:   0,                  // Which vertical position in that column
    //       tiles: [                   // The apps pinned into this group
    //         { url: "...", col: 0, row: 0, w: 1, h: 1 },
    //         ...
    //       ]
    //     },
    //     ...
    //   ]
    //
    // Older saves used a simpler flat format — readGroups() handles both.

    // ── readGroups — load and parse saved tile layout ─────────────────────────
    // Reads the JSON string from Plasmoid.configuration, validates it, and
    // returns an array of group objects.  Also handles the old flat format
    // (array of {url, col, row, w, h} objects) by wrapping them in one default group.
    function readGroups() {
        const raw = Plasmoid.configuration.tileLayout;
        if (!raw) return [];  // Nothing saved yet — return empty array
        try {
            const parsed = JSON.parse(raw);
            if (!Array.isArray(parsed) || parsed.length === 0) return [];

            // ── Backwards compatibility: old flat format ──────────────────
            // If the first element doesn't have a `tiles` array it's the old format.
            if (parsed[0].tiles === undefined) {
                const tiles = [];
                for (let i = 0; i < parsed.length; i++) {
                    const item = parsed[i];
                    if (typeof item === "string") {
                        // Very old format: just a URL string
                        tiles.push({ url: item, col: i % 4, row: Math.floor(i / 4), w: 1, h: 1 });
                    } else if (item && item.url) {
                        // Slightly newer flat format: {url, col, row, w, h}
                        tiles.push({
                            url: String(item.url),
                            col: typeof item.col === "number" ? item.col : 0,
                            row: typeof item.row === "number" ? item.row : 0,
                            w: Math.max(1, Math.min(2, item.w || 1)),   // Clamp to 1-2
                            h: Math.max(1, Math.min(2, item.h || 1))
                        });
                    }
                }
                // Wrap all old flat tiles into a single default group
                return [{
                    id: "group_default",
                    title: "",
                    col: 0,
                    row: 0,
                    tiles: tiles
                }];
            }

            // ── Current group format: parse each group object ─────────────
            // .filter(g => g.tiles.length > 0) removes any groups that ended up empty
            return parsed.map((g, gIdx) => ({
                id: g.id || ("group_" + gIdx),
                title: g.title || "",
                col: typeof g.col === "number" ? g.col : gIdx,
                row: typeof g.row === "number" ? g.row : 0,
                tiles: Array.isArray(g.tiles) ? g.tiles.map(t => ({
                    url: String(t.url),
                    col: typeof t.col === "number" ? t.col : 0,
                    row: typeof t.row === "number" ? t.row : 0,
                    w: Math.max(1, Math.min(2, t.w || 1)),
                    h: Math.max(1, Math.min(2, t.h || 1))
                })) : []
            })).filter(g => g.tiles.length > 0);
        } catch (e) {
            return [];  // JSON.parse failed — return empty (don't crash)
        }
    }

    // ── writeGroups — save tile layout to disk ────────────────────────────────
    // Takes an updated array of groups, removes empty ones, and saves it as a
    // JSON string.  Plasma automatically persists this to the user's config file.
    function writeGroups(newGroups) {
        const cleaned = newGroups.filter(g => g.tiles && g.tiles.length > 0);
        Plasmoid.configuration.tileLayout = JSON.stringify(cleaned);
    }

    // ── groups — the live in-memory copy of the group layout ──────────────────
    // This is a regular `property var` (not computed), so it can be assigned to.
    // Assigning a new value triggers QML's change-notification system, which
    // causes groupsLayout (below) to automatically recompute.
    property var groups: readGroups()

    // ── updateGroupTitle — rename a group ────────────────────────────────────
    // Creates a new copy of the groups array with one group's title changed,
    // then saves and updates the live `groups` property.
    //
    // QML CONCEPT — immutable-style updates:
    //   In QML, if you modify a property of an object inside an array, QML may
    //   not notice the change and won't re-render.  The safe pattern is to
    //   create a *new* array (using .map()) and assign it back, which definitely
    //   triggers the binding system.
    function updateGroupTitle(groupId, newTitle) {
        const updated = groups.map(g => {
            if (g.id === groupId) {
                // Object.assign copies all properties from g into a new object,
                // then overrides `title` with the new value.
                return Object.assign({}, g, { title: newTitle });
            }
            return g;
        });
        writeGroups(updated);
        groups = updated;
    }

    // ── pinnedIds — flat list of all pinned app URLs ──────────────────────────
    // This computed property (re-evaluates whenever `groups` changes) returns
    // a plain array of URL strings for every tile across all groups.
    // Used to quickly check whether an app is already pinned.
    readonly property var pinnedIds: {
        const ids = [];
        for (let g = 0; g < groups.length; g++) {
            const grp = groups[g];
            for (let i = 0; i < grp.tiles.length; i++) {
                ids.push(grp.tiles[i].url);
            }
        }
        return ids;
    }

    // ── isPinned — check if an app is on the tile grid ───────────────────────
    function isPinned(app) {
        if (!app || !app.url) return false;
        return pinnedIds.indexOf(app.url) !== -1;
    }

    // ── pinApp — add an app as a tile ────────────────────────────────────────
    // Pins the given `app` into the first group (or creates a new group if none
    // exist).  Finds the first free cell position using an occupancy grid.
    //
    // Parameters:
    //   app  — the app object from flatApps (must have .url)
    //   col, row — optional grid position override (defaults to auto-place)
    //   w, h     — optional initial tile size (1 or 2 each axis)
    function pinApp(app, col, row, w, h) {
        if (!app || !app.url || isPinned(app)) return;  // Already pinned, skip
        const targetW = Math.max(1, Math.min(2, w || 1));
        const targetH = Math.max(1, Math.min(2, h || 1));

        // Deep-copy the groups array so we can safely mutate without affecting
        // the original `groups` property until we're ready.
        const currentGroups = groups.map(g => ({
            id: g.id,
            title: g.title,
            col: g.col,
            row: g.row,
            tiles: g.tiles.slice()  // .slice() makes a shallow copy of the tiles array
        }));

        if (currentGroups.length === 0) {
            // No groups exist yet — create the very first group with this tile
            currentGroups.push({
                id: "group_" + Date.now(),  // Unique ID using current timestamp
                title: "",
                col: 0,
                row: 0,
                tiles: [{ url: app.url, col: 0, row: 0, w: targetW, h: targetH }]
            });
        } else {
            // Add to the first existing group
            const firstGroup = currentGroups[0];

            // Build an occupancy map: which cells are already taken?
            // Keys are "col,row" strings (e.g. "0,1"), values are true.
            const occupied = {};
            for (let i = 0; i < firstGroup.tiles.length; i++) {
                const t = firstGroup.tiles[i];
                for (let dc = 0; dc < (t.w || 1); dc++) {
                    for (let dr = 0; dr < (t.h || 1); dr++) {
                        occupied[(t.col + dc) + "," + (t.row + dr)] = true;
                    }
                }
            }

            // Find the first column×row position where our new tile (targetW × targetH) fits
            const maxR = fullRep.maxAllowedTileRow(0, targetH);
            let foundCol = 0, foundRow = 0, found = false;
            for (let c = 0; c < 50; c++) {
                for (let r = 0; r <= maxR; r++) {
                    let fits = true;
                    for (let dc = 0; dc < targetW && fits; dc++) {
                        for (let dr = 0; dr < targetH && fits; dr++) {
                            if (occupied[(c + dc) + "," + (r + dr)]) fits = false;
                        }
                    }
                    if (fits) { foundCol = c; foundRow = r; found = true; break; }
                }
                if (found) break;
            }
            firstGroup.tiles.push({ url: app.url, col: foundCol, row: foundRow, w: targetW, h: targetH });
        }

        writeGroups(currentGroups);
        groups = currentGroups;
    }

    // ── unpinApp — remove a tile from the grid ───────────────────────────────
    // Filters the tile out of whichever group contains it.
    // Also removes any group that becomes empty as a result.
    function unpinApp(app) {
        if (!app) return;
        const targetUrl = (typeof app === "string") ? app : app.url;
        const currentGroups = groups.map(g => ({
            id: g.id,
            title: g.title,
            col: g.col,
            row: g.row,
            tiles: g.tiles.filter(t => t.url !== targetUrl)  // Remove the matching tile
        })).filter(g => g.tiles.length > 0);  // Drop groups that are now empty

        writeGroups(currentGroups);
        groups = currentGroups;
    }

    // ── pushOverlappingInTiles — displace tiles that overlap a region ─────────
    // When a tile is resized or dropped onto a cell that another tile is using,
    // we need to move the existing tile out of the way.
    //
    // Parameters:
    //   tiles     — array of tile objects for a single group
    //   col/row   — top-left cell of the occupied region
    //   w/h       — size of the occupied region
    //   excludeIdx — index of the tile *causing* the overlap (skip itself)
    //
    // Returns a new tiles array with any overlapping tiles relocated.
    function pushOverlappingInTiles(tiles, col, row, w, h, excludeIdx) {
        const result = tiles.slice();  // Shallow copy so we don't mutate the original

        // Build a footprint of the blocking region
        const footprint = {};
        for (let dc = 0; dc < w; dc++) {
            for (let dr = 0; dr < h; dr++) {
                footprint[(col + dc) + "," + (row + dr)] = true;
            }
        }

        for (let i = 0; i < result.length; i++) {
            if (i === excludeIdx) continue;   // Don't move the tile that owns this footprint
            const t = result[i];
            const tw = t.w || 1;
            const th = t.h || 1;

            // Check if this tile overlaps with the footprint
            let overlaps = false;
            for (let dc = 0; dc < tw && !overlaps; dc++) {
                for (let dr = 0; dr < th && !overlaps; dr++) {
                    if (footprint[(t.col + dc) + "," + (t.row + dr)]) {
                        overlaps = true;
                    }
                }
            }

            if (overlaps) {
                // Find a free slot for the displaced tile (brute-force scan)
                const occ = Object.assign({}, footprint);
                for (let j = 0; j < result.length; j++) {
                    if (j === excludeIdx || j === i) continue;
                    const ot = result[j];
                    for (let dc = 0; dc < (ot.w || 1); dc++) {
                        for (let dr = 0; dr < (ot.h || 1); dr++) {
                            occ[(ot.col + dc) + "," + (ot.row + dr)] = true;
                        }
                    }
                }
                let placed = false;
                for (let c = 0; c < 50; c++) {
                    for (let r = 0; r <= 8; r++) {   // NOTE: r<=8 caps the displaced tile at row 8 max
                        let fits = true;
                        for (let dc = 0; dc < tw && fits; dc++) {
                            for (let dr = 0; dr < th && fits; dr++) {
                                if (occ[(c + dc) + "," + (r + dr)]) fits = false;
                            }
                        }
                        if (fits) {
                            result[i] = Object.assign({}, result[i], { col: c, row: r });
                            placed = true;
                            break;
                        }
                    }
                    if (placed) break;
                }
                if (!placed) {
                    // Last resort: put it just to the right of the blocking region
                    result[i] = Object.assign({}, result[i], { col: col + w, row: t.row });
                }
            }
        }
        return result;
    }

    // ── resizeTileInGroup — change a tile's size ──────────────────────────────
    // Resizes the tile at `tileIdx` inside the group with `groupId` to newW × newH.
    // Automatically displaces any tiles it would now overlap via pushOverlappingInTiles.
    function resizeTileInGroup(groupId, tileIdx, newW, newH) {
        const currentGroups = groups.map(g => ({
            id: g.id,
            title: g.title,
            col: g.col,
            row: g.row,
            tiles: g.tiles.slice()
        }));

        const targetGroup = currentGroups.find(g => g.id === groupId);
        if (!targetGroup || tileIdx < 0 || tileIdx >= targetGroup.tiles.length) return;

        const tile = targetGroup.tiles[tileIdx];

        // Enforce vertical screen limit: if resizing to newH would push the tile
        // below the screen, reduce newH to 1.
        const groupLayoutItem = groupsLayout.find(g => g.id === groupId);
        const groupY = groupLayoutItem ? groupLayoutItem.y : 0;
        const maxR = fullRep.maxAllowedTileRow(groupY, newH);
        if (tile.row > maxR) {
            newH = 1;
        }

        // First push away tiles that would be covered by the new size...
        targetGroup.tiles = pushOverlappingInTiles(targetGroup.tiles, tile.col, tile.row, newW, newH, tileIdx);
        // ...then apply the new size to the resized tile itself.
        targetGroup.tiles[tileIdx] = Object.assign({}, targetGroup.tiles[tileIdx], { w: newW, h: newH });

        writeGroups(currentGroups);
        groups = currentGroups;
    }

    // =========================================================================
    // SECTION: groupsLayout — computed pixel layout
    // =========================================================================
    //
    // `groupsLayout` is the computed "render-ready" version of `groups`.
    //
    // QML CONCEPT — computed property (binding):
    //   When you write `readonly property var foo: { ... }` with a code block,
    //   QML evaluates that block every time any dependency changes.  Here, if
    //   `groups` or `flatApps` or any of the geometry constants change, QML
    //   automatically re-runs this block and updates `groupsLayout`.
    //
    // It returns an array of objects, one per group, each like:
    //   {
    //     id, title, col, row,
    //     x, y,         ← pixel position on tileCanvas
    //     width, height ← pixel size of this group's bounding box
    //     tilesCount,
    //     tiles: [      ← enriched tile objects:
    //       { tileIndex, groupId, groupCol, groupRow, groupX, groupY,
    //         col, row, w, h, tile (raw), app (full app object) }
    //     ]
    //   }
    readonly property var groupsLayout: {
        // Build a URL→app lookup map for fast enrichment
        const byUrl = {};
        for (let i = 0; i < flatApps.length; i++) {
            const a = flatApps[i];
            if (a && a.url) byUrl[a.url] = a;
        }

        const headerH = fullRep.groupHeaderHeight;
        const gapX = fullRep.groupGapX;
        const gapY = fullRep.groupGapY;

        // ── Step 1: Group groups by their `col` value ──────────────────────
        // colMap maps column index → array of groups in that column
        const colMap = {};
        for (let i = 0; i < groups.length; i++) {
            const g = groups[i];
            const c = g.col || 0;
            if (!colMap[c]) colMap[c] = [];
            colMap[c].push(g);
        }

        // Sort column indices so we lay them out left to right
        const sortedCols = Object.keys(colMap).map(Number).sort((a, b) => a - b);

        // ── Step 2: Determine how wide each column needs to be ─────────────
        // A column is as wide as its widest group (or minimum 2 cells wide).
        const colWidths = {};
        for (const c of sortedCols) {
            let maxCols = 2; // At least 2 tile-widths wide
            for (const g of colMap[c]) {
                for (const t of g.tiles) {
                    maxCols = Math.max(maxCols, (t.col || 0) + (t.w || 1));
                }
            }
            colWidths[c] = maxCols * fullRep.unitStep - fullRep.cellSpacing;
        }

        // ── Step 3: Compute pixel X for each column ────────────────────────
        // colXs maps column index → pixel X position (left edge)
        const colXs = {};
        let curX = 0;
        for (const c of sortedCols) {
            colXs[c] = curX;
            curX += colWidths[c] + gapX;  // Move right by column width + gap
        }

        // ── Step 4: Compute pixel Y for each group, and enrich tiles ───────
        const result = [];
        for (const c of sortedCols) {
            // Sort groups in this column by their row index (top to bottom)
            const groupsInCol = colMap[c].slice().sort((a, b) => (a.row || 0) - (b.row || 0));
            let curY = 0;
            for (let gi = 0; gi < groupsInCol.length; gi++) {
                const g = groupsInCol[gi];

                // Compute bounding box: how many tile-columns and tile-rows does this group use?
                let maxTileCols = 2;
                let maxTileRows = 1;
                for (const t of g.tiles) {
                    maxTileCols = Math.max(maxTileCols, (t.col || 0) + (t.w || 1));
                    maxTileRows = Math.max(maxTileRows, (t.row || 0) + (t.h || 1));
                }
                const gWidth  = Math.max(colWidths[c], maxTileCols * fullRep.unitStep - fullRep.cellSpacing);
                const gHeight = headerH + maxTileRows * fullRep.unitStep - fullRep.cellSpacing;

                // Enrich tiles: merge raw tile data (col, row, w, h, url) with
                // the app object (name, icon, description) from flatApps.
                const enrichedTiles = [];
                for (let ti = 0; ti < g.tiles.length; ti++) {
                    const t = g.tiles[ti];
                    // Look up the app; use a fallback if the app is no longer installed
                    const app = byUrl[t.url] || {
                        name: i18n("Unknown"),
                        icon: "application-x-executable",
                        description: "",
                        url: t.url,
                        parentModel: null,
                        indexInParent: -1
                    };
                    enrichedTiles.push({
                        tileIndex: ti,         // Index within the parent group's tile array
                        groupId: g.id,
                        groupCol: g.col,
                        groupRow: g.row,
                        groupX: colXs[c],      // Pixel X of the group's left edge on tileCanvas
                        groupY: curY,           // Pixel Y of the group's top edge on tileCanvas
                        col: t.col || 0,        // Tile's grid column within the group
                        row: t.row || 0,        // Tile's grid row within the group
                        w: t.w || 1,
                        h: t.h || 1,
                        tile: t,               // Raw tile data (url, col, row, w, h)
                        app: app               // Full app info (name, icon, etc.)
                    });
                }

                result.push({
                    id: g.id,
                    title: g.title || "",
                    col: c,
                    row: g.row || 0,
                    x: colXs[c],
                    y: curY,
                    width: gWidth,
                    height: gHeight,
                    tilesCount: g.tiles.length,
                    tiles: enrichedTiles
                });

                curY += gHeight + gapY;  // Next group in this column starts below
            }
        }
        return result;
    }

    // ── totalCanvasWidth — how wide the scrollable tile area needs to be ──────
    // Finds the rightmost pixel of all groups combined.  The Flickable uses
    // this to know how far it can scroll horizontally.
    readonly property int totalCanvasWidth: {
        let max = 0;
        for (let i = 0; i < groupsLayout.length; i++) {
            const g = groupsLayout[i];
            max = Math.max(max, g.x + g.width);
        }
        return max;
    }

    // =========================================================================
    // SECTION: computeDropTarget — drag-and-drop hit testing
    // =========================================================================
    //
    // While a tile is being dragged, this function is called every time the
    // tile moves.  It takes the dragged tile's current pixel position on
    // tileCanvas and decides what should happen when the user releases the
    // mouse.
    //
    // Returns an object that describes the intended action:
    //   { action: "merge",            targetGroupId, targetCol, targetRow, ghostX/Y/W/H, isNewGroup }
    //   { action: "split_horizontal", newGroupCol, newGroupRow, targetCol/Row, ghostX/Y/W/H, isNewGroup }
    //   { action: "split_vertical",   newGroupCol, newGroupRow, targetCol/Row, ghostX/Y/W/H, isNewGroup }
    //
    // The ghost* fields are pixel coordinates for the preview "drop shadow" rectangle.
    function computeDropTarget(globalX, globalY, draggingW, draggingH, fromGroupId, fromTileIdx) {
        const uStep = fullRep.unitStep;
        const headerH = fullRep.groupHeaderHeight;
        const gapX = fullRep.groupGapX;
        const gapY = fullRep.groupGapY;
        const availH = fullRep.availableHeight;
        const layout = fullRep.groupsLayout;
        // Pixel size of the ghost (same as the tile being dragged)
        const ghostPixelW = draggingW * fullRep.cellSize + (draggingW - 1) * fullRep.cellSpacing;
        const ghostPixelH = draggingH * fullRep.cellSize + (draggingH - 1) * fullRep.cellSpacing;

        // Special case: nothing on screen yet — the tile creates the first group
        if (layout.length === 0) {
            return {
                action: "split_horizontal",
                newGroupCol: 0,
                newGroupRow: 0,
                targetCol: 0,
                targetRow: 0,
                ghostX: 0,
                ghostY: headerH,
                ghostW: ghostPixelW,
                ghostH: ghostPixelH,
                isNewGroup: true
            };
        }

        // ── Find the closest existing group ───────────────────────────────
        // We extend each group's hit area by ~70% of a cell on each side so it's
        // easy to land on.  The first matching group wins.
        let nearestGroup = null;
        for (let i = 0; i < layout.length; i++) {
            const g = layout[i];
            const marginX = uStep * 0.7;
            const marginY = uStep * 0.7;
            if (globalX >= g.x - marginX && globalX <= g.x + g.width + marginX &&
                globalY >= g.y - 15      && globalY <= g.y + g.height + marginY) {
                nearestGroup = g;
                break;
            }
        }

        if (nearestGroup) {
            const g = nearestGroup;
            // Convert pixel position into grid col/row relative to this group
            let rawCol = Math.max(0, Math.round((globalX - g.x) / uStep));
            let rawRow = Math.max(0, Math.round((globalY - (g.y + headerH)) / uStep));

            // Clamp: never push below the screen bottom
            const maxRow = fullRep.maxAllowedTileRow(g.y, draggingH);
            rawRow = Math.min(rawRow, maxRow);

            // Count tiles in this group that are NOT the tile being dragged
            let maxTileCol = 0, maxTileRow = 0, otherCount = 0;
            for (let i = 0; i < g.tiles.length; i++) {
                const t = g.tiles[i];
                if (g.id === fromGroupId && t.tileIndex === fromTileIdx) continue;
                otherCount++;
                maxTileCol = Math.max(maxTileCol, (t.col || 0) + (t.w || 1));
                maxTileRow = Math.max(maxTileRow, (t.row || 0) + (t.h || 1));
            }

            if (otherCount > 0) {
                // ── Horizontal split: tile dragged far to the right ────────
                // If the target column is at least 2 columns beyond the existing content,
                // OR the cursor is past the group's right edge, create a new horizontal group.
                if (rawCol >= maxTileCol + 2 || globalX > g.x + g.width + 30) {
                    const newX = g.x + g.width + gapX;
                    return {
                        action: "split_horizontal",
                        newGroupCol: g.col + 1,
                        newGroupRow: 0,
                        targetCol: 0,
                        targetRow: 0,
                        ghostX: newX,
                        ghostY: g.y + headerH,
                        ghostW: ghostPixelW,
                        ghostH: ghostPixelH,
                        isNewGroup: true
                    };
                }

                // ── Vertical split: tile dragged far downward ──────────────
                // If the target row is at least 2 rows below the existing content,
                // OR the cursor is past the group's bottom, create a new vertical group
                // (only if it fits on screen).
                if (rawRow >= maxTileRow + 2 || globalY > g.y + g.height + 25) {
                    const newGroupY = g.y + g.height + gapY;
                    const neededH = headerH + ghostPixelH;
                    if (newGroupY + neededH <= availH) {
                        return {
                            action: "split_vertical",
                            newGroupCol: g.col,
                            newGroupRow: g.row + 1,
                            targetCol: 0,
                            targetRow: 0,
                            ghostX: g.x,
                            ghostY: newGroupY + headerH,
                            ghostW: ghostPixelW,
                            ghostH: ghostPixelH,
                            isNewGroup: true
                        };
                    }
                    // Can't go below screen — clamp the row to the allowed maximum
                    rawRow = maxRow;
                }
            }

            // Default: merge into this group at the computed col/row
            return {
                action: "merge",
                targetGroupId: g.id,
                targetCol: rawCol,
                targetRow: rawRow,
                ghostX: g.x + rawCol * uStep,
                ghostY: g.y + headerH + rawRow * uStep,
                ghostW: ghostPixelW,
                ghostH: ghostPixelH,
                isNewGroup: false
            };
        }

        // ── Cursor is in empty space (not near any group) ─────────────────
        // Find the rightmost column so we can place a new group to its right.
        let maxColIdx = 0, lastColX = 0, lastColW = 0;
        for (let i = 0; i < layout.length; i++) {
            const g = layout[i];
            if (g.col >= maxColIdx) {
                maxColIdx = g.col;
                lastColX  = g.x;
                lastColW  = g.width;
            }
        }

        // Edge case: cursor dragged all the way to the left edge
        if (globalX < 0) {
            return {
                action: "split_horizontal",
                newGroupCol: 0,
                newGroupRow: 0,
                targetCol: 0,
                targetRow: 0,
                ghostX: 0,
                ghostY: headerH,
                ghostW: ghostPixelW,
                ghostH: ghostPixelH,
                isNewGroup: true
            };
        }

        // Default: create a new group to the right of all existing groups
        const newX = lastColX + lastColW + gapX;
        return {
            action: "split_horizontal",
            newGroupCol: maxColIdx + 1,
            newGroupRow: 0,
            targetCol: 0,
            targetRow: 0,
            ghostX: newX,
            ghostY: headerH,
            ghostW: ghostPixelW,
            ghostH: ghostPixelH,
            isNewGroup: true
        };
    }

    // =========================================================================
    // SECTION: commitTileDrop — finalise a drag-and-drop
    // =========================================================================
    //
    // Called when the user releases the mouse after dragging a tile.
    // Reads `draggingTileInfo` and `currentDropTarget`, then applies the
    // corresponding action (merge, split_horizontal, or split_vertical) to the
    // `groups` data model and saves it.
    function commitTileDrop() {
        if (!isDraggingTile || !currentDropTarget || !draggingTileInfo) {
            // Nothing to commit — just clean up state
            isDraggingTile = false;
            draggingTileInfo = null;
            currentDropTarget = null;
            return;
        }

        const dt = draggingTileInfo;   // Shorthand for the tile being dropped
        const target = currentDropTarget;
        const url = dt.url;
        const w = dt.w;
        const h = dt.h;
        const fromGId = dt.fromGroupId;

        // Deep-copy groups before modifying
        const newGroups = groups.map(g => ({
            id: g.id,
            title: g.title,
            col: g.col,
            row: g.row,
            tiles: g.tiles.slice()
        }));

        // ── Step 1: Remove the tile from its source group ─────────────────
        for (let i = 0; i < newGroups.length; i++) {
            if (newGroups[i].id === fromGId) {
                newGroups[i].tiles = newGroups[i].tiles.filter((t, idx) => !(t.url === url && idx === dt.fromTileIdx));
                break;
            }
        }

        // ── Step 2: Place the tile in its new location ────────────────────
        if (target.action === "merge") {
            // Merge into an existing group
            let tg = newGroups.find(g => g.id === target.targetGroupId);
            if (!tg && newGroups.length > 0) tg = newGroups[0];  // Fallback
            if (tg) {
                tg.tiles = pushOverlappingInTiles(tg.tiles, target.targetCol, target.targetRow, w, h);
                tg.tiles.push({ url: url, col: target.targetCol, row: target.targetRow, w: w, h: h });
            }
        } else if (target.action === "split_horizontal") {
            // Insert a new horizontal group column.
            // First, shift existing groups in that column and all columns to the right.
            for (let i = 0; i < newGroups.length; i++) {
                if (newGroups[i].col >= target.newGroupCol) {
                    newGroups[i].col += 1;
                }
            }
            newGroups.push({
                id: "group_" + Date.now(),
                title: "",
                col: target.newGroupCol,
                row: 0,
                tiles: [{ url: url, col: 0, row: 0, w: w, h: h }]
            });
        } else if (target.action === "split_vertical") {
            // Add a new group below the current one (same column)
            newGroups.push({
                id: "group_" + Date.now(),
                title: "",
                col: target.newGroupCol,
                row: target.newGroupRow,
                tiles: [{ url: url, col: 0, row: 0, w: w, h: h }]
            });
        }

        // Filter out any groups that ended up empty, then save
        const filtered = newGroups.filter(g => g.tiles.length > 0);
        writeGroups(filtered);
        groups = filtered;

        // Clear drag state
        isDraggingTile = false;
        draggingTileInfo = null;
        currentDropTarget = null;
    }

    // =========================================================================
    // SECTION: Search helpers
    // =========================================================================

    // ── isTileMatch — does an app name match the current search? ─────────────
    // Returns true if the search box is empty (show everything) or if the
    // app's name contains the search string (case-insensitive).
    function isTileMatch(app) {
        const q = fullRep.searchQuery.trim().toLowerCase();
        if (q.length === 0) return true;
        if (!app || !app.name) return false;
        return app.name.toLowerCase().indexOf(q) !== -1;
    }

    // ── handleSearchChanged — auto-switch to All Apps on no tile match ────────
    // If the user types something that matches nothing on the tile grid,
    // automatically open the All Apps list and focus its search field.
    function handleSearchChanged() {
        const q = fullRep.searchQuery.trim().toLowerCase();
        if (q.length === 0) return;
        let anyMatch = false;
        for (let g = 0; g < groupsLayout.length && !anyMatch; g++) {
            for (let t = 0; t < groupsLayout[g].tiles.length; t++) {
                if (isTileMatch(groupsLayout[g].tiles[t].app)) {
                    anyMatch = true;
                    break;
                }
            }
        }
        if (!anyMatch) {
            fullRep.showAllPrograms = true;
            allProgramsViewItem.grabSearchFocus();
        }
    }

    // ── isDarkBg — is the current background dark? ───────────────────────────
    // Used to decide whether text should be white or follow the theme colour.
    // Uses the standard luminance formula (weighted sum of R, G, B channels).
    // Values < 0.65 are considered "dark enough" to use white text.
    readonly property bool isDarkBg: {
        const c = Qt.color(Plasmoid.configuration.menuBgColor.length > 0
            ? Plasmoid.configuration.menuBgColor
            : (Plasmoid.configuration.tileColorMode === 1 ? "#1D1D1D" : Kirigami.Theme.backgroundColor));
        return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) < 0.65;
    }

    // ── tileColorForIndex — pick a tile background colour ────────────────────
    // Given a tile's index (position in the group's tile array), returns the
    // colour that tile should use based on the "Tile colors" setting.
    function tileColorForIndex(i) {
        switch (Plasmoid.configuration.tileColorMode) {
        case 1: // Classic Windows 8 palette — cycle through the 12 classic colours
            return classicPalette[i % classicPalette.length];
        case 2: { // Single accent color — alternates between normal and slightly darker
            const c = Plasmoid.configuration.accentColor;
            return (i % 2 === 0) ? c : Qt.darker(c, 1.15);
        }
        case 3: // Native KDE style — transparent so the Tile draws its own background
            return "transparent";
        default: { // Follow Plasma color scheme — varies the theme highlight colour slightly
            const base = Kirigami.Theme.highlightColor;
            const step = i % 3;
            if (step === 0) return base;
            if (step === 1) return Qt.lighter(base, 1.25);
            return Qt.darker(base, 1.25);
        }
        }
    }

    // =========================================================================
    // SECTION: Background layers
    // =========================================================================
    //
    // The background is built from three independent layers stacked on top of
    // each other.  Which layers are visible depends on settings:
    //
    //   Layer 1 — semi-transparent dark overlay (for the blurred/transparent mode)
    //   Layer 2 — solid colour rectangle (either theme colour or custom colour)
    //   Layer 3 — optional custom background image at 35% opacity
    //
    // We draw our own background because we use NoBackground hint in main.qml
    // (to remove the Plasma dialog frame).

    // Layer 1: semi-transparent overlay — only visible when "transparent" is on
    //          and no custom colour is set.  Gives a blurred-glass look.
    Rectangle {
        anchors.fill: parent
        color: "transparent"
        visible: Plasmoid.configuration.transparentBackground && Plasmoid.configuration.menuBgColor.length === 0

        // Inner rectangle provides the dark tint (80% opaque theme/classic colour)
        Rectangle {
            anchors.fill: parent
            color: {
                const opaque = Plasmoid.configuration.tileColorMode === 1
                    ? "#1D1D1D" : Kirigami.Theme.backgroundColor;
                const c = Qt.color(opaque);
                return Qt.rgba(c.r, c.g, c.b, 0.82);  // ~82% opaque
            }
        }
    }

    // Layer 2: solid colour rectangle.
    //   - Visible when *not* in transparent mode, OR when a custom colour is set.
    //   - Colour priority: custom colour > classic black > theme background
    Rectangle {
        anchors.fill: parent
        color: Plasmoid.configuration.menuBgColor.length > 0
            ? Plasmoid.configuration.menuBgColor
            : (Plasmoid.configuration.tileColorMode === 1 ? "#1D1D1D" : Kirigami.Theme.backgroundColor)
        visible: !Plasmoid.configuration.transparentBackground
                 || Plasmoid.configuration.menuBgColor.length > 0
    }

    // Layer 3: background image at 35% opacity (decorative, allows tiles to remain readable)
    Image {
        anchors.fill: parent
        source: Plasmoid.configuration.menuBgImage.length > 0 ? Plasmoid.configuration.menuBgImage : ""
        visible: Plasmoid.configuration.menuBgImage.length > 0
        fillMode: Image.PreserveAspectCrop  // Scale to fill, crop edges rather than squish
        opacity: 0.35
    }

    // =========================================================================
    // SECTION: Main UI — Header bar + tile grid
    // =========================================================================

    // QML CONCEPT — ColumnLayout:
    //   A ColumnLayout stacks its children vertically (one below the other).
    //   Children with `Layout.fillWidth: true` stretch to fill the available width.
    //   Children with `Layout.fillHeight: true` grab all remaining vertical space.
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing * 2
        spacing: Kirigami.Units.largeSpacing
        visible: !fullRep.showAllPrograms  // Hidden when All Apps view is active

        // ── Header bar ────────────────────────────────────────────────────
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 3

            // "Start" title in the top-left corner
            Kirigami.Heading {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: i18n("Start")
                level: 1
                font.weight: Font.Light
            }

            // Search box in the centre of the header
            PlasmaComponents3.TextField {
                id: searchField
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                width: Kirigami.Units.gridUnit * 20
                placeholderText: i18n("Type to search apps…")
                clearButtonShown: true     // Shows an × button to clear the text
                text: fullRep.searchQuery  // Bound to the shared searchQuery property

                // When text changes, update the shared property and check for matches
                onTextChanged: {
                    if (fullRep.searchQuery !== text) {
                        fullRep.searchQuery = text;
                        fullRep.handleSearchChanged();
                    }
                }
            }

            // Right side of the header: pin button + username + avatar
            RowLayout {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Kirigami.Units.smallSpacing

                // Button to open the "Pin Apps" drawer
                PlasmaComponents3.ToolButton {
                    icon.name: "list-add-symbolic"
                    text: i18n("Pin apps")
                    display: PlasmaComponents3.ToolButton.IconOnly  // Show only the icon, not the text label
                    PlasmaComponents3.ToolTip.visible: hovered
                    PlasmaComponents3.ToolTip.text: i18n("Open app puller drawer to pin tiles")
                    onClicked: fullRep.showPuller = !fullRep.showPuller  // Toggle drawer
                }

                // Display the logged-in user's full name (or login name as fallback)
                PlasmaComponents3.Label {
                    text: kuser.fullName.length > 0 ? kuser.fullName : kuser.loginName
                }

                // User avatar — clicking it opens the session power menu
                KirigamiAddons.Avatar {
                    id: avatar
                    implicitWidth: Kirigami.Units.gridUnit * 2.2
                    implicitHeight: implicitWidth
                    source: kuser.faceIconUrl    // Path to the user's profile picture
                    name: kuser.fullName.length > 0 ? kuser.fullName : kuser.loginName

                    // Make the avatar clickable
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sessionMenu.popup()  // Show the power menu below
                    }

                    // Session power menu (Lock / Log Out / Sleep / Restart / Shut Down)
                    // QML CONCEPT — PlasmaComponents3.Menu:
                    //   This is an invisible pop-up that appears only when .popup() is called.
                    //   Each child MenuItem is one entry in the menu.
                    //   `visible:` on a MenuItem hides or shows the option based on what
                    //   the system supports.
                    PlasmaComponents3.Menu {
                        id: sessionMenu
                        y: parent.height  // Position the menu just below the avatar

                        PlasmaComponents3.MenuItem {
                            visible: sessionManagement.canLock
                            text: i18n("Lock")
                            icon.name: "system-lock-screen"
                            onClicked: sessionManagement.lock()
                        }
                        PlasmaComponents3.MenuItem {
                            visible: sessionManagement.canLogout
                            text: i18n("Log Out…")
                            icon.name: "system-log-out"
                            onClicked: sessionManagement.requestLogout()
                        }
                        PlasmaComponents3.MenuItem {
                            visible: sessionManagement.canSuspend
                            text: i18n("Sleep")
                            icon.name: "system-suspend"
                            onClicked: sessionManagement.suspend()
                        }
                        PlasmaComponents3.MenuItem {
                            visible: sessionManagement.canReboot
                            text: i18n("Restart…")
                            icon.name: "system-reboot"
                            onClicked: sessionManagement.requestReboot()
                        }
                        PlasmaComponents3.MenuItem {
                            visible: sessionManagement.canShutdown
                            text: i18n("Shut Down…")
                            icon.name: "system-shutdown"
                            onClicked: sessionManagement.requestShutdown()
                        }
                    }
                }
            }
        }

        // ── Group-based Tile Grid Canvas ──────────────────────────────────
        // QML CONCEPT — Flickable:
        //   A Flickable is a scrollable area.  Its `contentWidth`/`contentHeight`
        //   define the total scrollable area; its own width/height defines the
        //   visible viewport.  Children inside it can be larger than the viewport
        //   and the user can scroll to see them.
        Flickable {
            id: tileScroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true                // Hide content that overflows the viewport edges
            visible: fullRep.groupsLayout.length > 0  // Only show when there are tiles

            // The canvas is as wide as all groups combined (plus some padding).
            // Height is locked to the viewport — we only scroll horizontally.
            contentWidth: Math.max(width, fullRep.totalCanvasWidth + Kirigami.Units.gridUnit * 6)
            contentHeight: height

            // ── Horizontal scroll via mouse wheel ─────────────────────────
            // QML CONCEPT — WheelHandler:
            //   By default, Flickable only scrolls in the direction of its
            //   overflow.  Since we overflow horizontally, a plain scroll
            //   would do nothing (vertical wheel on horizontal content).
            //   WheelHandler intercepts the wheel event and manually adjusts
            //   contentX.  `target: null` means "don't auto-scroll any target
            //   — we handle it ourselves".
            WheelHandler {
                target: null
                enabled: Plasmoid.configuration.scrollHorizontal  // Respect the user setting
                onWheel: event => {
                    const max = Math.max(0, tileScroll.contentWidth - tileScroll.width);
                    tileScroll.contentX = Math.max(0, Math.min(max, tileScroll.contentX - event.angleDelta.y));
                }
            }

            // The actual canvas Item inside the Flickable.
            // All group Items and the ghost rectangle live here.
            Item {
                id: tileCanvas
                width: tileScroll.contentWidth
                height: tileScroll.contentHeight

                // ── Drop ghost (drag preview) ──────────────────────────────
                // This semi-transparent rectangle shows where the dragged tile
                // will land.  It's positioned by currentDropTarget.ghostX/Y.
                //
                // QML CONCEPT — Behavior:
                //   `Behavior on x { NumberAnimation { duration: 60 } }` means
                //   "whenever the `x` property changes, animate it smoothly over
                //   60 milliseconds instead of snapping instantly".  This gives
                //   the ghost a nice sliding effect as it snaps to grid cells.
                Rectangle {
                    id: dropGhost
                    visible: fullRep.isDraggingTile && fullRep.currentDropTarget !== null
                    x: fullRep.currentDropTarget ? fullRep.currentDropTarget.ghostX : 0
                    y: fullRep.currentDropTarget ? fullRep.currentDropTarget.ghostY : 0
                    width: fullRep.currentDropTarget ? fullRep.currentDropTarget.ghostW : fullRep.cellSize
                    height: fullRep.currentDropTarget ? fullRep.currentDropTarget.ghostH : fullRep.cellSize
                    radius: 2
                    color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.25)
                    border.color: Kirigami.Theme.highlightColor
                    border.width: 2
                    z: 50  // z controls stacking order — higher z appears in front
                    Behavior on x { NumberAnimation { duration: 60 } }
                    Behavior on y { NumberAnimation { duration: 60 } }

                    // "New group" badge — appears above the ghost when a new group would be created
                    Rectangle {
                        anchors.bottom: parent.top
                        anchors.bottomMargin: 4
                        anchors.left: parent.left
                        height: 22
                        width: ghostBadgeLabel.implicitWidth + 12
                        radius: 2
                        color: Kirigami.Theme.highlightColor
                        visible: fullRep.currentDropTarget && fullRep.currentDropTarget.isNewGroup

                        PlasmaComponents3.Label {
                            id: ghostBadgeLabel
                            anchors.centerIn: parent
                            text: i18n("New group")
                            color: "white"
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                    }
                }

                // ── Group Repeater ─────────────────────────────────────────
                // QML CONCEPT — Repeater:
                //   A Repeater creates one copy of its `delegate` for each item
                //   in its `model`.  Here `model` is `fullRep.groupsLayout` —
                //   an array of group objects.  Each copy gets `modelData` set
                //   to the corresponding array element.
                Repeater {
                    id: groupRepeater
                    model: fullRep.groupsLayout  // One delegate per group

                    delegate: Item {
                        id: groupItem
                        property var groupData: modelData  // The group's layout object

                        // Position this group at its computed pixel coordinates
                        x: modelData.x
                        y: modelData.y
                        width: modelData.width
                        height: modelData.height

                        // While a tile from THIS group is being dragged, raise this
                        // group's z so the dragged tile floats above all other groups.
                        z: (fullRep.isDraggingTile && fullRep.draggingTileInfo && fullRep.draggingTileInfo.fromGroupId === modelData.id) ? 500 : 1

                        // ── Group heading (editable label above the tiles) ──
                        Item {
                            id: groupHeaderItem
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: fullRep.groupHeaderHeight

                            // The heading is an editable text field so the user can
                            // click it and type a group name.
                            PlasmaComponents3.TextField {
                                id: groupTitleField
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.title
                                placeholderText: i18n("Name group")  // Shown when empty
                                font.pixelSize: 17
                                font.weight: Font.Normal
                                // Adapt text colour to the background brightness
                                color: fullRep.isDarkBg ? "#FFFFFF" : Kirigami.Theme.textColor
                                placeholderTextColor: fullRep.isDarkBg ? "#80FFFFFF" : Kirigami.Theme.disabledTextColor
                                selectByMouse: true  // Allow the user to select text with the mouse

                                // Custom background: transparent normally, slight tint on hover,
                                // highlighted border when focused.
                                background: Rectangle {
                                    color: groupTitleField.activeFocus
                                        ? (fullRep.isDarkBg ? "#35FFFFFF" : Kirigami.Theme.focusColor)
                                        : (titleHover.hovered ? (fullRep.isDarkBg ? "#18FFFFFF" : "#18000000") : "transparent")
                                    border.color: groupTitleField.activeFocus ? Kirigami.Theme.highlightColor : "transparent"
                                    border.width: groupTitleField.activeFocus ? 1 : 0
                                    radius: 2
                                }

                                // QML CONCEPT — HoverHandler:
                                //   HoverHandler detects when the mouse is over an Item.
                                //   `titleHover.hovered` is true when the cursor is over the text field.
                                HoverHandler {
                                    id: titleHover
                                }

                                // Save the title when the user presses Enter or clicks away
                                onEditingFinished: {
                                    fullRep.updateGroupTitle(modelData.id, text.trim());
                                }

                                // Keyboard shortcuts for the heading field
                                Keys.onReturnPressed: focus = false     // Commit on Enter
                                Keys.onEscapePressed: {
                                    text = modelData.title;             // Discard changes on Escape
                                    focus = false;
                                }
                            }
                        }

                        // ── Tile area (all tiles inside this group) ────────
                        Item {
                            id: groupTilesArea
                            anchors.top: groupHeaderItem.bottom  // Start just below the heading
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom

                            // Tile Repeater — one tileContainer per tile in this group
                            Repeater {
                                model: modelData.tiles  // Array of enriched tile objects

                                delegate: Item {
                                    id: tileContainer
                                    property var tileData: modelData
                                    property int tileIdx: modelData.tileIndex
                                    property string groupId: modelData.groupId

                                    // QML CONCEPT — Binding { when: ... }:
                                    //   Normally `x: modelData.col * fullRep.unitStep` would be a
                                    //   simple binding.  But while dragging, the MouseArea overrides
                                    //   the position.  If we kept the binding active it would fight
                                    //   with the drag and snap back.
                                    //   `Binding { when: !tile.isDragging }` applies the formula
                                    //   only when NOT dragging.  During a drag the position is
                                    //   controlled by the MouseArea instead.
                                    Binding { target: tileContainer; property: "x"; value: modelData.col * fullRep.unitStep; when: !tile.isDragging }
                                    Binding { target: tileContainer; property: "y"; value: modelData.row * fullRep.unitStep; when: !tile.isDragging }

                                    // Size in pixels: w cells × cellSize + (w-1) gaps
                                    width: modelData.w * fullRep.cellSize + (modelData.w - 1) * fullRep.cellSpacing
                                    height: modelData.h * fullRep.cellSize + (modelData.h - 1) * fullRep.cellSpacing

                                    z: tile.isDragging ? 999 : 1  // Dragging tile floats above all others

                                    // Fade out tiles that don't match the search query
                                    opacity: fullRep.isTileMatch(modelData.app) ? 1.0 : 0.25
                                    Behavior on opacity { NumberAnimation { duration: 120 } }

                                    // ── The actual Tile widget ─────────────────
                                    Tile {
                                        id: tile
                                        anchors.fill: parent
                                        dragTarget: tileContainer          // Drag moves tileContainer, not the Tile itself
                                        nativeStyle: Plasmoid.configuration.tileColorMode === 3
                                        tileColor: fullRep.tileColorForIndex(modelData.tileIndex)
                                        iconSource: modelData.app.icon
                                        label: modelData.app.name
                                        tooltipText: modelData.app.description && modelData.app.description.length > 0
                                                     ? modelData.app.description : modelData.app.name
                                        showTooltip: Plasmoid.configuration.showTooltips && !tile.isDragging
                                        showLabel: Plasmoid.configuration.showLabels
                                        animate: Plasmoid.configuration.animateTiles && !tile.isDragging

                                        // Click the tile → launch the app
                                        onActivated: fullRep.activateApp(modelData.app)

                                        // Right-click → show context menu
                                        onContextMenuRequested: (mx, my) => {
                                            tileContextMenu.tileItem  = modelData;
                                            tileContextMenu.groupId   = modelData.groupId;
                                            tileContextMenu.tileIndex = modelData.tileIndex;
                                            tileContextMenu.popup();
                                        }

                                        // ── Drag lifecycle handler ─────────────
                                        // Fires when dragging starts or ends (tile.isDragging flips)
                                        onIsDraggingChanged: {
                                            if (tile.isDragging) {
                                                // Drag started: record what tile is being dragged
                                                fullRep.isDraggingTile = true;
                                                fullRep.draggingTileInfo = {
                                                    url: modelData.app.url,
                                                    w: modelData.w,
                                                    h: modelData.h,
                                                    fromGroupId: modelData.groupId,
                                                    fromTileIdx: modelData.tileIndex,
                                                    name: modelData.app.name,
                                                    icon: modelData.app.icon
                                                };
                                                // Compute initial drop target for the ghost
                                                const globalX = groupItem.x + tileContainer.x;
                                                const globalY = groupItem.y + fullRep.groupHeaderHeight + tileContainer.y;
                                                fullRep.currentDropTarget = fullRep.computeDropTarget(
                                                    globalX, globalY, modelData.w, modelData.h, modelData.groupId, modelData.tileIndex
                                                );
                                            } else {
                                                // Drag ended: snap back visually, then commit the drop
                                                if (fullRep.isDraggingTile) {
                                                    tileContainer.x = modelData.col * fullRep.unitStep;
                                                    tileContainer.y = modelData.row * fullRep.unitStep;
                                                    fullRep.commitTileDrop();
                                                }
                                            }
                                        }

                                        // ── Resize handle events ───────────────
                                        // onResizeDelta fires while the user drags the corner handle.
                                        // We compute the new snap size and update the ghost.
                                        onResizeDelta: (dx, dy) => {
                                            // Convert raw pixel delta into column/row counts (clamped 1-2)
                                            const rawCols = (tileContainer.width + dx) / fullRep.unitStep;
                                            const rawRows = (tileContainer.height + dy) / fullRep.unitStep;
                                            const newCols = Math.max(1, Math.min(2, Math.round(rawCols)));
                                            const newRows = Math.max(1, Math.min(2, Math.round(rawRows)));

                                            // Show the ghost at the snapped size
                                            fullRep.currentDropTarget = {
                                                action: "resize",
                                                ghostX: groupItem.x + tileContainer.x,
                                                ghostY: groupItem.y + fullRep.groupHeaderHeight + tileContainer.y,
                                                ghostW: newCols * fullRep.cellSize + (newCols - 1) * fullRep.cellSpacing,
                                                ghostH: newRows * fullRep.cellSize + (newRows - 1) * fullRep.cellSpacing,
                                                isNewGroup: false
                                            };
                                            fullRep.isDraggingTile = true;
                                            fullRep.draggingTileInfo = {
                                                groupId: modelData.groupId,
                                                tileIndex: modelData.tileIndex,
                                                w: newCols,
                                                h: newRows
                                            };
                                        }

                                        // onResizeCommitted fires when the user releases the corner handle.
                                        // Apply the new size to the data model.
                                        onResizeCommitted: {
                                            if (fullRep.draggingTileInfo && fullRep.draggingTileInfo.w) {
                                                fullRep.resizeTileInGroup(
                                                    modelData.groupId,
                                                    modelData.tileIndex,
                                                    fullRep.draggingTileInfo.w,
                                                    fullRep.draggingTileInfo.h
                                                );
                                            }
                                            fullRep.isDraggingTile = false;
                                            fullRep.draggingTileInfo = null;
                                            fullRep.currentDropTarget = null;
                                        }
                                    }

                                    // ── Ghost update while dragging ────────────
                                    // These handlers fire whenever the tile container moves
                                    // (which happens continuously while dragging).
                                    // We recompute computeDropTarget so the ghost tracks the cursor.
                                    onXChanged: {
                                        if (tile.isDragging) {
                                            const gx = groupItem.x + x;
                                            const gy = groupItem.y + fullRep.groupHeaderHeight + y;
                                            fullRep.currentDropTarget = fullRep.computeDropTarget(
                                                gx, gy, modelData.w, modelData.h, modelData.groupId, modelData.tileIndex
                                            );
                                        }
                                    }
                                    onYChanged: {
                                        if (tile.isDragging) {
                                            const gx = groupItem.x + x;
                                            const gy = groupItem.y + fullRep.groupHeaderHeight + y;
                                            fullRep.currentDropTarget = fullRep.computeDropTarget(
                                                gx, gy, modelData.w, modelData.h, modelData.groupId, modelData.tileIndex
                                            );
                                        }
                                    }

                                    // HoverHandler tracks whether the mouse is over this tile container.
                                    // The unpin button reads tileHover.hovered to decide its opacity.
                                    HoverHandler {
                                        id: tileHover
                                    }

                                    // ── Unpin button (×) ───────────────────────
                                    // Appears in the top-right corner of the tile on hover.
                                    // Clicking it removes the tile from the grid.
                                    PlasmaComponents3.ToolButton {
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: 2
                                        z: 10  // Draw above the tile
                                        visible: !tile.isDragging
                                        opacity: tileHover.hovered ? 1 : 0   // Fade in/out on hover
                                        Behavior on opacity { NumberAnimation { duration: 100 } }
                                        icon.name: "window-close-symbolic"
                                        implicitWidth: Kirigami.Units.gridUnit * 1.4
                                        implicitHeight: implicitWidth
                                        onClicked: fullRep.unpinApp(modelData.app)

                                        PlasmaComponents3.ToolTip.visible: hovered
                                        PlasmaComponents3.ToolTip.text: i18n("Unpin from Start")
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── Empty state — shown when no tiles are pinned ──────────────────
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: fullRep.groupsLayout.length === 0  // Only shown when tile grid is empty
            spacing: Kirigami.Units.largeSpacing

            Item { Layout.fillHeight: true }  // Spacer — pushes content to the vertical centre

            PlasmaComponents3.Label {
                Layout.alignment: Qt.AlignHCenter
                text: i18n("No tiles pinned yet")
                font.pixelSize: Kirigami.Units.gridUnit * 2.2
                opacity: 0.7
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: Kirigami.Units.largeSpacing

                PlasmaComponents3.Button {
                    text: i18n("Pull apps to pin…")
                    icon.name: "list-add-symbolic"
                    onClicked: fullRep.showPuller = true
                }

                PlasmaComponents3.Button {
                    text: i18n("Open All Apps")
                    icon.name: "go-down-symbolic"
                    onClicked: fullRep.showAllPrograms = true
                }
            }

            Item { Layout.fillHeight: true }  // Spacer
        }
    }

    // =========================================================================
    // SECTION: "All Apps" button (Windows 8 down-arrow)
    // =========================================================================
    // Floating button at the bottom centre of the screen.
    // Clicking it opens the AllProgramsView list.
    PlasmaComponents3.ToolButton {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Kirigami.Units.largeSpacing
        visible: !fullRep.showAllPrograms
        icon.name: "go-down-symbolic"
        text: i18n("All apps")
        display: PlasmaComponents3.ToolButton.TextUnderIcon  // Show icon above text label
        onClicked: {
            fullRep.showAllPrograms = true;
            allProgramsViewItem.grabSearchFocus();  // Move cursor into the All Apps search field
        }
    }

    // =========================================================================
    // SECTION: All Programs View
    // =========================================================================
    // The AllProgramsView is kept alive at all times (not created/destroyed
    // dynamically) to avoid rebuild lag when switching back from the tile grid.
    // It is simply hidden (visible: false) when not in use.
    AllProgramsView {
        id: allProgramsViewItem
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing * 2
        visible: fullRep.showAllPrograms

        // Pass cached data from main.qml through to the All Apps view
        apps: fullRep.flatApps
        prebuiltRowsByName: fullRep.allRowsByName
        prebuiltRowsByCategory: fullRep.allRowsByCategory
        pinnedIds: fullRep.pinnedIds
        searchQuery: fullRep.searchQuery

        // Sync search query back to the main state if the user types in All Apps
        onSearchQueryChanged: {
            if (fullRep.searchQuery !== searchQuery) {
                fullRep.searchQuery = searchQuery;
            }
        }

        // "Back" button in All Apps → return to the tile grid
        onBack: {
            fullRep.showAllPrograms = false;
            searchField.forceActiveFocus();
            searchField.cursorPosition = searchField.text.length;
        }

        onAppActivated: app => fullRep.activateApp(app)
        onPinApp:       app => fullRep.pinApp(app)
        onUnpinApp:     app => fullRep.unpinApp(app)
    }

    // =========================================================================
    // SECTION: Pin Apps Drawer (side panel)
    // =========================================================================
    // A slide-in panel on the right side of the screen listing all installed apps.
    // The user can click the pin/unpin button next to each app to toggle it on the grid.
    Rectangle {
        id: pullerDrawer
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: Math.min(Kirigami.Units.gridUnit * 22, parent.width * 0.35)  // Max 35% of screen width
        visible: fullRep.showPuller && !fullRep.showAllPrograms
        color: Kirigami.Theme.backgroundColor
        border.color: Kirigami.Theme.separatorColor
        border.width: 1
        z: 50  // Float above the tile grid

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.smallSpacing

            // Drawer header: title + close button
            RowLayout {
                Layout.fillWidth: true

                Kirigami.Heading {
                    text: i18n("Pin Apps")
                    level: 2
                    Layout.fillWidth: true
                }

                PlasmaComponents3.ToolButton {
                    icon.name: "window-close-symbolic"
                    onClicked: fullRep.showPuller = false
                }
            }

            // Filter field — narrows the list as the user types
            PlasmaComponents3.TextField {
                id: pullerSearch
                Layout.fillWidth: true
                placeholderText: i18n("Filter apps…")
                clearButtonShown: true
            }

            // Scrollable list of all installed apps
            ListView {
                id: pullerList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                reuseItems: true  // Reuse delegate items for better performance when scrolling
                spacing: 4

                // Filter flatApps by the search text.
                // QML CONCEPT — inline computed property:
                //   `property var x: { ... }` evaluates the block every time a
                //   dependency (pullerSearch.text, fullRep.flatApps) changes.
                property var filteredApps: {
                    const q = pullerSearch.text.trim().toLowerCase();
                    if (!q) return fullRep.flatApps;
                    return fullRep.flatApps.filter(a => a.name && a.name.toLowerCase().indexOf(q) !== -1);
                }

                model: filteredApps

                // One row per app in the filtered list
                delegate: Item {
                    width: pullerList.width
                    height: Kirigami.Units.gridUnit * 2.4

                    // Hover highlight background
                    Rectangle {
                        anchors.fill: parent
                        color: Kirigami.Theme.hoverColor
                        opacity: pullerItemMouse.containsMouse ? 0.4 : 0
                        radius: 2
                    }

                    // Row contents: icon + name + pin/unpin button
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: Kirigami.Units.smallSpacing

                        Kirigami.Icon {
                            source: modelData.icon
                            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                            Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                        }

                        PlasmaComponents3.Label {
                            text: modelData.name
                            Layout.fillWidth: true
                            elide: Text.ElideRight  // Add "…" if name is too long
                        }

                        // Pin / Unpin toggle button
                        PlasmaComponents3.ToolButton {
                            icon.name: fullRep.isPinned(modelData) ? "window-unpin-symbolic" : "list-add-symbolic"
                            display: PlasmaComponents3.ToolButton.IconOnly
                            onClicked: {
                                if (fullRep.isPinned(modelData)) fullRep.unpinApp(modelData);
                                else fullRep.pinApp(modelData);
                            }
                            PlasmaComponents3.ToolTip.visible: hovered
                            PlasmaComponents3.ToolTip.text: fullRep.isPinned(modelData) ? i18n("Unpin from Start") : i18n("Pin to Start")
                        }
                    }

                    // Clicking anywhere on the row also toggles the pin state
                    MouseArea {
                        id: pullerItemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton
                        onClicked: {
                            if (fullRep.isPinned(modelData)) fullRep.unpinApp(modelData);
                            else fullRep.pinApp(modelData);
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // SECTION: Tile context menu (right-click)
    // =========================================================================
    // A minimal context menu that currently only offers "Unpin from Start".
    PlasmaComponents3.Menu {
        id: tileContextMenu
        // These properties are set just before popup() is called so the menu
        // knows which tile was right-clicked.
        property var tileItem: null
        property string groupId: ""
        property int tileIndex: -1

        PlasmaComponents3.MenuItem {
            text: i18n("Unpin from Start")
            icon.name: "window-unpin-symbolic"
            onClicked: {
                if (tileContextMenu.tileItem && tileContextMenu.tileItem.app) {
                    fullRep.unpinApp(tileContextMenu.tileItem.app);
                }
            }
        }
    }
}
