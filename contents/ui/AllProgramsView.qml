/*
 * AllProgramsView.qml
 *
 * This file defines the "All Apps" screen of the Windows 8-style Start Screen
 * plasmoid. It shows every installed application in a scrollable, columnar grid,
 * lets the user switch between "sorted by name" and "sorted by category" views,
 * supports live search filtering, and lets the user pin/unpin apps to the Start
 * Screen tiles.
 *
 * ── What is QML? ────────────────────────────────────────────────────────────
 * QML (Qt Modeling Language) is a declarative language for building user
 * interfaces. Instead of writing step-by-step instructions like you would in
 * C++, you *describe* what the UI should look like and how elements relate to
 * each other. Qt (and therefore KDE Plasma) figures out how to render and
 * update it automatically.
 *
 * ── How this file is structured ─────────────────────────────────────────────
 * 1. Import statements  – pull in libraries of pre-built UI components.
 * 2. Root Item          – the invisible "canvas" that everything lives on.
 * 3. Properties         – pieces of data the component owns and exposes.
 * 4. Signals            – events this component can fire so a parent can react.
 * 5. Functions          – reusable JavaScript helpers.
 * 6. Visual children    – the actual widgets arranged on screen.
 */

// ── Imports ──────────────────────────────────────────────────────────────────
// Each "import" line brings a *module* into scope so you can use its types.
// Think of it like "using namespace" in C++ or "import" in Python.

import QtQuick                          // Core QML: Item, Rectangle, MouseArea, etc.
import QtQuick.Layouts                  // Layout helpers: RowLayout, ColumnLayout, GridLayout
import QtQuick.Controls as QQC2         // Standard desktop controls (ComboBox, etc.) – aliased "QQC2"
import org.kde.plasma.plasmoid          // KDE Plasma-specific plasmoid API
import org.kde.plasma.components as PlasmaComponents3  // KDE's themed UI components (Label, ToolButton…)
import org.kde.kirigami as Kirigami     // KDE's design system: spacing units, icons, theming

/*
 * Item – the invisible base element
 * ──────────────────────────────────
 * "Item" is the most fundamental building block in QML. It has no visual
 * appearance by itself (no background, no border) but it can contain other
 * elements, respond to input, and act as a layout container.
 *
 * Every QML file's top-level element is called the *root* element.
 * "id: root" gives this element a name so other elements in this file can
 * refer to it as "root". IDs must be unique within a file.
 *
 * "anchors.fill: parent" means: stretch this item to exactly cover whatever
 * element contains it. "parent" is a built-in QML reference to the enclosing
 * element. Anchors are QML's main layout mechanism for positioning.
 */
Item {
    id: root
    anchors.fill: parent

    // ── Data Properties ───────────────────────────────────────────────────────
    /*
     * "property var" declares a piece of data that this component *owns*.
     * "var" is a generic JavaScript-style type: it can hold anything –
     * numbers, strings, arrays, objects. Using typed properties (string, int,
     * bool) is preferred when possible because QML can optimise them, but for
     * complex or unknown shapes "var" is the right choice.
     *
     * Properties are *reactive*: whenever a property changes, any binding that
     * depends on it is automatically re-evaluated. This is QML's superpower –
     * you rarely need to manually update the UI; it stays in sync on its own.
     */

    // Array of { name, description, icon, category, parentModel, indexInParent }
    // This is the raw, flat list of every installed app.
    // Each element is a plain JavaScript object with those fields.
    property var apps: []

    // Pre-processed versions of the app list, already grouped and sorted.
    // Instead of sorting/grouping every time the view renders, we compute these
    // once when apps change and cache them here for speed.
    // Each element is either an *app row* OR a *header row* (e.g. the letter "A").
    property var prebuiltRowsByName: []
    property var prebuiltRowsByCategory: []

    // ── Synchronized search query ─────────────────────────────────────────────
    /*
     * "property string" is a *typed* property. QML knows it always holds text.
     * This query string is kept in sync with the search field below so that
     * the parent component can also read/write it (e.g. to pre-fill a search
     * when the user starts typing on the tile screen).
     */
    property string searchQuery: ""

    // Urls of currently pinned apps, so rows can show the right pin/unpin icon.
    // A plain JavaScript array of URL strings.
    property var pinnedIds: []

    /*
     * Function: isPinned(app)
     * ────────────────────────
     * A "function" in QML is a JavaScript function attached to the component.
     * It is callable from anywhere that has a reference to this Item.
     *
     * Array.indexOf() returns -1 when the item is not found, so comparing to
     * -1 tells us whether the app's URL is in our pinned list.
     *
     * "app && ..." is a short-circuit guard: if "app" is null or undefined,
     * the rest of the expression is skipped and "false" is returned safely.
     */
    function isPinned(app) {
        return app && pinnedIds.indexOf(app.url) !== -1;
    }

    // ── Group mode ────────────────────────────────────────────────────────────
    /*
     * "property int" stores an integer. Here it acts like an enum:
     *   0 = sort by name (A-Z)   – matches Windows 8's "Apps by name"
     *   1 = sort by category     – matches Windows 8's "Apps by category"
     *
     * Changing this property automatically re-runs the "rows" binding below,
     * which switches which pre-built list is displayed.
     */
    // 0 = by name (A-Z), 1 = by category - matches Windows 8's "Apps by
    // name / by category" dropdown.
    property int groupMode: 0

    // ── Signals ───────────────────────────────────────────────────────────────
    /*
     * A *signal* is a notification that this component broadcasts when
     * something important happens. The parent component can listen for it
     * using "onSignalName: { ... }" syntax.
     *
     * Think of signals like JavaScript custom events (dispatchEvent / addEventListener).
     * They decouple the child (this view) from the parent: the child just says
     * "something happened", and the parent decides what to do about it.
     *
     * "signal back()" – fired when the user presses the Back button.
     *   The parent should navigate away from this view.
     *
     * "signal appActivated(var app)" – fired when the user clicks an app row.
     *   The "var app" is the app object (name, icon, url …) that was clicked.
     *   The parent launches the app.
     *
     * "signal pinApp(var app)" / "signal unpinApp(var app)" – fired when the
     *   user clicks the pin/unpin button on a row. The parent updates the
     *   tile grid accordingly.
     */
    signal back()
    signal appActivated(var app)
    signal pinApp(var app)
    signal unpinApp(var app)

    // ── Functions ─────────────────────────────────────────────────────────────

    /*
     * grabSearchFocus()
     * ──────────────────
     * Moves keyboard focus to the search field so the user can start typing
     * immediately without clicking first.
     *
     * forceActiveFocus() – asks the Qt focus system to give keyboard input to
     *   this element right now, even if another element currently owns focus.
     *
     * deselect() – clears any text selection so the cursor is a blinking line,
     *   not a highlighted block.
     *
     * cursorPosition = searchField.text.length – places the cursor at the
     *   very end of whatever text is already in the field, so typing appends.
     */
    function grabSearchFocus() {
        searchField.forceActiveFocus();
        searchField.deselect();
        searchField.cursorPosition = searchField.text.length;
    }

    /*
     * filterRows(prebuilt, q)
     * ────────────────────────
     * Returns a filtered version of a pre-built row list (either byName or
     * byCategory) that only contains rows whose app name contains the query "q".
     *
     * Parameters:
     *   prebuilt – an array of row objects; each is either a header
     *              ({isHeader:true, label:"A"}) or an app row ({app: {...}}).
     *   q        – the search string, already lowercased.
     *
     * The algorithm:
     *   • Walk every row in order.
     *   • When a header is encountered, remember it but do NOT add it yet –
     *     we only want headers that have at least one matching app below them.
     *   • When an app row is encountered and its name contains "q", add the
     *     pending header (once) then add the app row.
     *
     * This preserves the grouped structure (letter / category dividers) even
     * after filtering, just like Windows 8 does.
     */
    function filterRows(prebuilt, q) {
        // Safety check: if there are no rows at all, return an empty array.
        if (!prebuilt || prebuilt.length === 0) return [];
        // If the query is blank, show everything unfiltered.
        if (!q || q.length === 0) return prebuilt;

        const result = [];
        let currentHeader = null;   // The most recently seen header row
        let headerHasMatches = false; // Whether we've already added that header

        for (let i = 0; i < prebuilt.length; i++) {
            const row = prebuilt[i];

            if (row.isHeader) {
                // New group header – store it but don't emit it yet.
                currentHeader = row;
                headerHasMatches = false;
            } else {
                // App row – check if its name matches the query.
                const name = row.app && row.app.name ? row.app.name.toLowerCase() : "";
                if (name.indexOf(q) !== -1) {
                    // First match in this group → emit the header first.
                    if (currentHeader && !headerHasMatches) {
                        result.push(currentHeader);
                        headerHasMatches = true;
                    }
                    result.push(row);
                }
            }
        }
        return result;
    }

    // ── Computed "rows" property ──────────────────────────────────────────────
    /*
     * "property var rows" with a *binding expression* (the { … } block) is a
     * computed property. QML evaluates this expression once immediately, and
     * then re-evaluates it automatically whenever any property it reads changes.
     *
     * Here it reads "searchQuery" and "groupMode", so whenever either changes
     * (user types in the search box, or switches the dropdown) the grid's
     * model updates instantly with no extra code.
     *
     * Steps:
     *  1. Trim and lowercase the query so search is case-insensitive.
     *  2. Pick the right pre-built list (by name or by category).
     *  3. Call filterRows() and return the result.
     */
    property var rows: {
        const q = searchQuery.trim().toLowerCase();
        const prebuilt = (groupMode === 1) ? prebuiltRowsByCategory : prebuiltRowsByName;
        return filterRows(prebuilt, q);
    }

    // ── Property change handler: onSearchQueryChanged ─────────────────────────
    /*
     * "on<PropertyName>Changed" is a built-in *signal handler* that QML
     * automatically calls whenever the named property's value changes.
     *
     * Here we keep the visible text in the search field in sync with the
     * "searchQuery" property. If a parent component sets root.searchQuery
     * programmatically, this handler makes sure the text field reflects it.
     * The guard (searchField.text !== searchQuery) prevents an infinite loop:
     * without it, updating the field would trigger onTextChanged, which would
     * set searchQuery, which would trigger this handler again, and so on.
     */
    onSearchQueryChanged: {
        if (searchField.text !== searchQuery) {
            searchField.text = searchQuery;
        }
    }

    // ── Visual Layout ─────────────────────────────────────────────────────────
    /*
     * ColumnLayout
     * ─────────────
     * A ColumnLayout stacks its children *vertically* (top to bottom) and lets
     * them participate in Qt's layout system. Children can say
     * "Layout.fillWidth: true" to stretch to the available width, or give
     * preferred sizes with "Layout.preferredWidth/Height".
     *
     * "spacing" is the gap (in pixels) between children.
     * "Kirigami.Units.largeSpacing" is a design-system constant – using it
     * instead of a hard-coded pixel value ensures the UI looks right on all
     * screen densities and respects the user's preferred font size.
     */
    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.largeSpacing

        // ── Top bar ───────────────────────────────────────────────────────────
        /*
         * RowLayout works like ColumnLayout but arranges children *horizontally*.
         * "Layout.fillWidth: true" tells the parent ColumnLayout to give this
         * row all available horizontal space.
         */
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            /*
             * PlasmaComponents3.ToolButton
             * ─────────────────────────────
             * A themed icon+text button provided by KDE Plasma's component library.
             * It automatically picks up the system colour scheme and icon theme.
             *
             * "icon.name" – looks up a named icon from the system icon theme
             *   (here "go-up-symbolic" is a standard up-arrow / back icon).
             * "text" – the label shown next to the icon.
             * "display: TextBesideIcon" – show both the icon AND the text side-by-side.
             * "onClicked" – a built-in signal handler that fires when the button
             *   is clicked. Here it emits "root.back()" to tell the parent to
             *   navigate away from this view.
             *
             * "i18n(...)" is KDE's internationalisation function. It marks the
             * string for translation so the UI works in non-English locales.
             */
            PlasmaComponents3.ToolButton {
                icon.name: "go-up-symbolic"
                text: i18n("Back")
                display: PlasmaComponents3.ToolButton.TextBesideIcon
                onClicked: root.back()
            }

            /*
             * Kirigami.Heading
             * ─────────────────
             * A styled text element that follows typographic hierarchy.
             * "level: 1" is the largest heading (like <h1> in HTML).
             * "Layout.leftMargin" adds space to the left of this item
             * within the RowLayout.
             */
            Kirigami.Heading {
                text: i18n("Apps")
                level: 1
                Layout.leftMargin: Kirigami.Units.largeSpacing
            }

            /*
             * QQC2.ComboBox (drop-down selector)
             * ────────────────────────────────────
             * A standard desktop drop-down that lets the user pick one option
             * from a list. Here it switches between "by name" and "by category".
             *
             * "model" – the list of options. Here it's a JavaScript array with
             *   two translated strings.
             * "currentIndex" – which item is currently selected. We bind it to
             *   "root.groupMode" so the ComboBox always reflects the current mode.
             * "onActivated" – fires when the user picks a new item. "index" is
             *   the zero-based position of the chosen item. We write it back to
             *   "root.groupMode", which triggers the rows binding to re-compute.
             *
             * "index =>" is an arrow function (ES6 JavaScript) – it's a concise
             * way to write a function that receives the chosen index as an argument.
             */
            QQC2.ComboBox {
                Layout.leftMargin: Kirigami.Units.smallSpacing
                currentIndex: root.groupMode
                model: [i18n("by name"), i18n("by category")]
                onActivated: index => root.groupMode = index
            }

            /*
             * Spacer
             * ───────
             * An empty Item with "Layout.fillWidth: true" acts as a flexible
             * spacer. It expands to fill all remaining horizontal space in the
             * RowLayout, pushing the search field to the right edge.
             * This is QML's equivalent of a CSS "flex: 1" spacer div.
             */
            Item { Layout.fillWidth: true }

            /*
             * PlasmaComponents3.TextField (search box)
             * ─────────────────────────────────────────
             * A single-line text input styled to match the Plasma theme.
             *
             * "id: searchField" – gives this element a name so other parts of
             *   the file can reference it (e.g. grabSearchFocus() above).
             * "Layout.preferredWidth" – the ideal width. "Kirigami.Units.gridUnit"
             *   is roughly one line-height; multiplying by 16 gives a wide field.
             * "placeholderText" – greyed-out hint text shown when the field is empty.
             * "clearButtonShown: true" – shows an ✕ button to clear the text.
             * "text: root.searchQuery" – initial binding (overridden below).
             *
             * "onTextChanged" – fires every time the text changes (each keystroke).
             *   The guard prevents the infinite loop described in onSearchQueryChanged.
             *
             * "Component.onCompleted" – a special signal that fires once, after this
             *   element has been fully created and its properties initialised.
             *   Here we set the initial text from the shared property, ensuring the
             *   field is populated even if searchQuery was set before this view loaded.
             */
            PlasmaComponents3.TextField {
                id: searchField
                Layout.preferredWidth: Kirigami.Units.gridUnit * 16
                placeholderText: i18n("Type to search apps…")
                clearButtonShown: true
                text: root.searchQuery
                onTextChanged: {
                    if (root.searchQuery !== text) {
                        root.searchQuery = text;
                    }
                }
                Component.onCompleted: {
                    text = root.searchQuery;
                }
            }
        } // end RowLayout (top bar)

        // ── App Grid ──────────────────────────────────────────────────────────
        /*
         * GridView
         * ─────────
         * GridView is QML's *virtualised* grid. "Virtualised" means it only
         * creates the visible cells in memory – even if your model has 1 000
         * apps, GridView only ever keeps a handful of delegate objects alive
         * and recycles them as you scroll. This makes it very fast.
         *
         * Key properties:
         *   model        – the data source. Here it's "root.rows": an array of
         *                  plain JavaScript objects. GridView creates one delegate
         *                  per element of this array.
         *   delegate     – the QML component (template) used to display each item.
         *   cellWidth / cellHeight – fixed size of every grid cell.
         *   flow         – GridView.FlowTopToBottom means items fill *downward*
         *                  within a column before starting a new column to the
         *                  right. This gives a Windows-8-style vertical list that
         *                  scrolls horizontally.
         *   clip: true   – hides content that overflows the GridView's bounds.
         *   reuseItems   – when the user scrolls, old delegate instances are
         *                  recycled instead of destroyed and recreated, improving
         *                  scrolling performance.
         *
         * "Layout.fillWidth / fillHeight" tell the parent ColumnLayout to give
         * this GridView all remaining space.
         */
        GridView {
            id: grid
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            reuseItems: true
            flow: GridView.FlowTopToBottom
            cellWidth: Kirigami.Units.gridUnit * 15
            cellHeight: Kirigami.Units.gridUnit * 2.2
            model: root.rows

            // ── Horizontal scroll via mouse wheel ─────────────────────────────
            /*
             * WheelHandler
             * ─────────────
             * WheelHandler listens for mouse-wheel events. By default GridView
             * scrolls vertically, but our layout scrolls *horizontally* (columns).
             * This handler intercepts the wheel and converts vertical scroll
             * (angleDelta.y) into horizontal content offset (contentX).
             *
             * "target: null" – we handle the event ourselves instead of letting
             *   Qt forward it to a target item.
             *
             * "onWheel: event => { … }" – called for each wheel notch.
             *   event.angleDelta.y is positive when scrolling up, negative when
             *   scrolling down. Subtracting it from contentX moves the grid left
             *   when scrolling down (natural direction for horizontal content).
             *
             * Math.max / Math.min clamp the value so we can't scroll past the
             * start or end of the content.
             */
            WheelHandler {
                target: null
                onWheel: event => {
                    // "max" is the furthest right we can scroll without going past the content.
                    const max = Math.max(0, grid.contentWidth - grid.width);
                    // Clamp contentX between 0 (leftmost) and max (rightmost).
                    grid.contentX = Math.max(0, Math.min(max, grid.contentX - event.angleDelta.y));
                }
            }

            // ── Delegate: the template for each cell ──────────────────────────
            /*
             * "delegate" is a *component template*. GridView stamps out one copy
             * of this Item for every element in its model, injecting the data
             * from that element via the special "modelData" variable.
             *
             * "modelData" – inside a delegate, this automatically refers to the
             *   current model element (the JavaScript object from root.rows).
             *   It will be either a header object {isHeader:true, label:"A"} or
             *   an app object {isHeader:false, app:{name,icon,url,description…}}.
             *
             * Because both types share the same cell size, we show/hide the
             * relevant visual children using "visible: modelData.isHeader" and
             * "visible: !modelData.isHeader".
             */
            delegate: Item {
                // Every delegate cell must match the grid's cell dimensions.
                width: grid.cellWidth
                height: grid.cellHeight

                // ── Group header (letter "A", "B", … or category name) ────────
                /*
                 * ColumnLayout stacks the label and the separator line vertically
                 * at the bottom of the cell, giving the classic Windows 8 look
                 * where the letter is printed near the bottom of a taller cell.
                 *
                 * "visible: modelData.isHeader" – QML properties are live
                 *   expressions. This hides the whole subtree when the current
                 *   row is an app row (not a header).
                 *
                 * "anchors.bottom: parent.bottom" pins the layout to the cell's
                 *   bottom edge. Combined with the other anchors it stretches it
                 *   left-to-right and aligns it downward.
                 */
                ColumnLayout {
                    visible: modelData.isHeader
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: Kirigami.Units.smallSpacing
                    spacing: 2

                    /*
                     * PlasmaComponents3.Label
                     * ────────────────────────
                     * A themed text label. "font.bold: true" and "font.pixelSize"
                     * style it as a prominent group header.
                     *
                     * "elide: Text.ElideRight" – if the label is wider than the
                     *   available space, it shows "…" at the right rather than
                     *   overflowing or wrapping.
                     *
                     * The ternary expression "modelData.isHeader ? … : """
                     * is a safety guard: if this cell is somehow shown when
                     * it is not a header, the text is blank.
                     */
                    PlasmaComponents3.Label {
                        text: modelData.isHeader ? modelData.label : ""
                        font.bold: true
                        font.pixelSize: Kirigami.Units.gridUnit * 0.9
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    /*
                     * Rectangle – a plain filled rectangle.
                     * Used here as a 1-pixel horizontal separator line.
                     * "Kirigami.Theme.separatorColor" picks the correct colour
                     * from the current system colour scheme automatically.
                     */
                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Kirigami.Theme.separatorColor
                    }
                } // end header ColumnLayout

                // ── Hover highlight for app rows ───────────────────────────────
                /*
                 * Rectangle used as a highlight layer.
                 * It covers the whole cell ("anchors.fill: parent") but starts
                 * transparent ("opacity: 0") and fades to semi-opaque when the
                 * mouse hovers over "rowMouse" (the MouseArea below).
                 *
                 * "Kirigami.Theme.hoverColor" – the theme's recommended colour
                 *   for hover states. Using theme colours ensures the plasmoid
                 *   looks correct in light/dark/custom colour schemes.
                 *
                 * "Behavior on opacity" – declares a *transition* that runs
                 *   whenever "opacity" changes. "NumberAnimation { duration: 100 }"
                 *   smoothly interpolates opacity over 100 milliseconds instead
                 *   of snapping instantly. This is QML's animation system.
                 */
                Rectangle {
                    visible: !modelData.isHeader
                    anchors.fill: parent
                    color: Kirigami.Theme.hoverColor
                    opacity: rowMouse.containsMouse ? 0.5 : 0
                    Behavior on opacity { NumberAnimation { duration: 100 } }
                }

                // ── Click handler for app rows ────────────────────────────────
                /*
                 * MouseArea
                 * ──────────
                 * MouseArea is an invisible rectangle that captures mouse events
                 * (clicks, hover, drag) over whatever area it covers.
                 *
                 * "id: rowMouse" – named so the highlight Rectangle above can
                 *   read "rowMouse.containsMouse" to know whether to show the hover.
                 *
                 * "hoverEnabled: true" – by default MouseArea only notices clicks;
                 *   setting this to true also tracks when the pointer enters/leaves
                 *   ("containsMouse" becomes true/false accordingly).
                 *
                 * "cursorShape: Qt.PointingHandCursor" – changes the mouse cursor
                 *   to a hand pointer (👆) when hovering, signalling the item is
                 *   clickable – the same visual cue browsers use for links.
                 *
                 * "onClicked" – fires on a left-click release. We emit
                 *   "root.appActivated(modelData.app)" to tell the parent to
                 *   launch the chosen application.
                 *
                 * ── ToolTip ──
                 * "PlasmaComponents3.ToolTip.*" are *attached properties*.
                 * They hook into the Plasma tooltip system without needing a
                 * separate ToolTip element. When .visible is true and the pointer
                 * has been still for .delay milliseconds, a tooltip pop-up appears
                 * with .text as its content. Here we show the app's description
                 * (if it has one) while the mouse is hovering.
                 */
                MouseArea {
                    id: rowMouse
                    visible: !modelData.isHeader
                    enabled: !modelData.isHeader
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (modelData && modelData.app) {
                            root.appActivated(modelData.app);
                        }
                    }

                    // Show a tooltip only when: this is an app row, the mouse
                    // is over the item, and the app actually has a description.
                    PlasmaComponents3.ToolTip.visible: !modelData.isHeader && containsMouse
                                                        && modelData.app && modelData.app.description
                                                        && modelData.app.description.length > 0
                    // The tooltip text is the app's description string.
                    PlasmaComponents3.ToolTip.text: (!modelData.isHeader && modelData.app) ? (modelData.app.description || "") : ""
                    // Wait 500 ms before showing the tooltip (avoids flicker on fast mouse moves).
                    PlasmaComponents3.ToolTip.delay: 500
                } // end MouseArea

                // ── App row visual content ────────────────────────────────────
                /*
                 * RowLayout places its children side-by-side (left → right).
                 * We put three things in a row: the app icon, the app name, and
                 * the pin/unpin button.
                 *
                 * "anchors.leftMargin / rightMargin" add a little padding so the
                 * content doesn't touch the cell edges.
                 */
                RowLayout {
                    visible: !modelData.isHeader
                    anchors.fill: parent
                    anchors.leftMargin: Kirigami.Units.smallSpacing
                    anchors.rightMargin: Kirigami.Units.smallSpacing
                    spacing: Kirigami.Units.smallSpacing

                    /*
                     * Kirigami.Icon
                     * ──────────────
                     * Renders an icon from the system icon theme or a file path.
                     * "source" accepts an icon name string or a URL.
                     * "Layout.preferredWidth/Height" set the desired size in pixels;
                     * "Kirigami.Units.iconSizes.medium" is typically 22 px.
                     *
                     * The ternary guard "(!modelData.isHeader && modelData.app) ? … : """
                     * is repeated here for safety – if "modelData.app" is somehow
                     * null or undefined we don't want a JavaScript error.
                     */
                    Kirigami.Icon {
                        source: (!modelData.isHeader && modelData.app) ? modelData.app.icon : ""
                        Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                    }

                    /*
                     * PlasmaComponents3.Label (app name)
                     * ────────────────────────────────────
                     * "Layout.fillWidth: true" makes this label expand to fill all
                     * horizontal space between the icon and the pin button, pushing
                     * the pin button to the far right.
                     * "elide: Text.ElideRight" truncates long names with "…".
                     */
                    PlasmaComponents3.Label {
                        text: (!modelData.isHeader && modelData.app) ? modelData.app.name : ""
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    /*
                     * Pin / Unpin ToolButton
                     * ──────────────────────
                     * A small square icon button on the right edge of the row.
                     *
                     * "implicitWidth / implicitHeight" – the button's "natural"
                     *   size hint. The layout will try to use this size unless
                     *   constrained. We set both to the same value to make it square.
                     *
                     * "icon.name" – ternary: if the app is already pinned show
                     *   "window-unpin-symbolic" (a remove icon), otherwise show
                     *   "window-pin-symbolic" (a pin icon).
                     *
                     * "onClicked" – emits either root.unpinApp or root.pinApp
                     *   depending on the current state, letting the parent update
                     *   the tile grid.
                     *
                     * The button also has its own ToolTip (attached properties again)
                     * that shows "Pin to Start" or "Unpin from Start" on hover.
                     * "PlasmaComponents3.ToolTip.visible: hovered" – "hovered" is a
                     * built-in property of ToolButton that is true while the pointer
                     * is over the button.
                     */
                    PlasmaComponents3.ToolButton {
                        visible: !modelData.isHeader && !!modelData.app
                        implicitWidth: Kirigami.Units.gridUnit * 1.4
                        implicitHeight: implicitWidth
                        icon.name: (!modelData.isHeader && modelData.app && root.isPinned(modelData.app))
                                   ? "window-unpin-symbolic" : "window-pin-symbolic"
                        onClicked: {
                            if (root.isPinned(modelData.app)) {
                                root.unpinApp(modelData.app);
                            } else {
                                root.pinApp(modelData.app);
                            }
                        }

                        // Show tooltip while the button itself is hovered.
                        PlasmaComponents3.ToolTip.visible: hovered
                        // Text switches between "Pin to Start" and "Unpin from Start"
                        // to match the current state.
                        PlasmaComponents3.ToolTip.text: (!modelData.isHeader && modelData.app && root.isPinned(modelData.app))
                                                         ? i18n("Unpin from Start") : i18n("Pin to Start")
                    } // end pin ToolButton

                } // end app row RowLayout

            } // end delegate Item

        } // end GridView

    } // end root ColumnLayout

} // end root Item
