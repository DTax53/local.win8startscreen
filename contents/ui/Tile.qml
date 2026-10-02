/*
 * Tile.qml — A single "tile" for the Windows-8-style Start Screen plasmoid.
 *
 * WHAT IS QML?
 * QML (Qt Modeling Language) is a declarative UI language. Instead of writing
 * step-by-step instructions ("draw a rectangle, then place text inside it"),
 * you DESCRIBE what the UI should look like and how it should behave, and the
 * Qt runtime figures out how to render it. Each "thing" you describe is called
 * an ITEM or an ELEMENT.
 *
 * WHAT IS A PLASMOID?
 * A plasmoid is a small widget (applet) that runs inside the KDE Plasma desktop
 * shell — on the panel, the desktop, or the lock screen. Each plasmoid is just
 * a folder of QML files that Plasma loads and displays.
 *
 * HOW THIS FILE FITS IN:
 * This file defines ONE reusable tile. The parent screen creates many of these
 * tiles (one per app shortcut) and arranges them in a grid. Think of this file
 * as a blueprint / template — every individual tile is built from it.
 */

// ─── IMPORTS ─────────────────────────────────────────────────────────────────
// "import" brings in a QML module so we can use the types it provides.

import QtQuick
// QtQuick is the foundational QML module. It provides the most common building
// blocks: Rectangle, Text, Image, MouseArea, animations, etc.

import org.kde.kirigami as Kirigami
// Kirigami is KDE's UI component library. It provides higher-level widgets
// (icons, cards, theme color tokens) and is the standard way KDE apps/plasmoids
// access the current desktop theme (colors, sizes, etc.).
// The "as Kirigami" part lets us write "Kirigami.Something" instead of the
// long reverse-DNS name every time.

import org.kde.plasma.components as PlasmaComponents3
// PlasmaComponents3 is a KDE library of Plasma-themed UI widgets: labels,
// buttons, tool-tips, combo boxes, etc. Using these instead of plain QtQuick
// widgets ensures everything looks consistent with the rest of the desktop.
// "as PlasmaComponents3" is just a shorter alias we can use in the file.

// ─── ROOT ELEMENT ─────────────────────────────────────────────────────────────
// Every QML file has exactly ONE root element. Everything else lives inside it.
// Here the root is a Rectangle — a colored, optionally rounded box.
// The parent (whoever creates a Tile) will set its x, y, width, and height.
Rectangle {
    // "id" gives this element a unique name so other parts of the same file
    // can refer to it. "tile" is the name we chose; it could be anything.
    // IDs are only visible inside this file — they are NOT exposed to the outside.
    id: tile

    // ── PROPERTY ALIASES ──────────────────────────────────────────────────────
    // A "property alias" creates a shortcut that POINTS TO another property
    // somewhere deeper inside this component. Instead of making the caller
    // reach inside (tile.icon.source), we expose a friendly name at the top
    // level (tile.iconSource). Changes to the alias automatically change the
    // real property, and vice-versa — they are the SAME storage location.

    // Lets callers set the icon image by writing:  myTile.iconSource = "..."
    // Without this alias the caller would have to know the internal "icon" id.
    property alias iconSource: icon.source

    // Lets callers set the label text by writing:  myTile.label = "Calculator"
    property alias label: label.text

    // ── CUSTOM PROPERTIES ─────────────────────────────────────────────────────
    // "property <type> <name>: <defaultValue>" declares a new data field on
    // this component, similar to a member variable in a class. Callers can read
    // and write these from outside. The type system helps catch mistakes early.

    // The text shown in the hover tooltip (empty = no tooltip).
    property string tooltipText: ""

    // Whether to show the tooltip at all. Set to false to suppress it entirely.
    property bool showTooltip: true

    // Whether scale-animation plays when pressing / dragging. Setting this
    // false makes the tile feel "instant" (useful for reduced-motion prefs).
    property bool animate: true

    // Whether to show the app name label at the bottom of the tile.
    // Large tiles always benefit from labels; tiny icon-only tiles may not.
    property bool showLabel: true

    // ── DRAG-RELATED ALIASES ──────────────────────────────────────────────────
    // These expose drag internals so the parent grid can wire up drag-and-drop.

    // "drag.target" is the Item that physically moves around the screen while
    // the user drags. The parent sets this to whatever element should float.
    property alias dragTarget: mouse.drag.target

    // "readonly" means this property can be READ by outsiders but only WRITTEN
    // internally (inside this file). It's a one-way window — callers can watch
    // the value but cannot change it directly.
    // "mouse.drag.active" is true whenever a drag gesture is in progress.
    readonly property alias isDragging: mouse.drag.active

    // ── COLOR LOGIC ───────────────────────────────────────────────────────────
    // The caller sets tileColor (not Rectangle's own `color`) so this
    // component can decide the real fill itself based on nativeStyle.
    property color tileColor: "transparent"
    // "Native KDE style": a flat theme-colored card (like Kickoff/Kickerdash
    // tiles) instead of a solid colored block. When true, tileColor is ignored.
    property bool nativeStyle: false

    // ── COMPUTED / DERIVED PROPERTY ───────────────────────────────────────────
    // This property has no explicit setter; its value is CALCULATED from other
    // values automatically. QML's binding engine re-evaluates it whenever
    // "width" or "height" changes — no manual refresh needed.
    // "isWide" is true when the tile is at least 1.4× as wide as it is tall
    // (i.e. a landscape/rectangular tile vs. a square tile).
    readonly property bool isWide: width > height * 1.4

    // ── SIGNALS ───────────────────────────────────────────────────────────────
    // A SIGNAL is an event that this component broadcasts to whoever created it.
    // Think of it as "hey, something happened — react if you care."
    // The caller connects to these signals using "onActivated: { ... }" syntax.

    // Emitted when the user left-clicks (or taps) the tile.
    signal activated()

    // Emitted on right-click. We pass the mouse coordinates so the caller can
    // pop up a context menu exactly where the user clicked.
    // Parameters inside () are called SIGNAL ARGUMENTS.
    signal contextMenuRequested(real mouseX, real mouseY)

    // Emitted continuously while the user drags the resize handle.
    // dx/dy = how many pixels the handle moved since the last event.
    signal resizeDelta(real dx, real dy)

    // Emitted once when the user releases the resize handle.
    // The parent can now snap the tile to a grid or save the new size.
    signal resizeCommitted()

    // ── THEME-AWARE TEXT COLOR ────────────────────────────────────────────────
    // "Kirigami.Theme.textColor" reads the current desktop theme's foreground
    // color — it adapts automatically when the user switches between light and
    // dark themes. On non-native (colorful) tiles we always use white so that
    // text stays readable on any tile color.
    readonly property color textColor: nativeStyle ? Kirigami.Theme.textColor : "white"

    // ── ROOT RECTANGLE PROPERTIES ─────────────────────────────────────────────
    // These are built-in Rectangle properties (inherited from the QtQuick type).

    // "color" is the Rectangle's fill color.
    // The "? :" syntax is a TERNARY (conditional) expression:
    //   condition ? valueIfTrue : valueIfFalse
    // So: if nativeStyle is true → use the theme background color;
    //     otherwise → use the caller-supplied tileColor.
    color: nativeStyle ? Kirigami.Theme.backgroundColor : tileColor

    // "border.width" is the thickness of the rectangle's outline in pixels.
    // We show a thicker border while dragging to give a visual "grabbed" cue.
    border.width: isDragging ? 2 : (nativeStyle ? 1 : 0)

    // "border.color" is the outline color. While dragging, use the theme's
    // highlight (accent) color; otherwise use the subtle separator color.
    border.color: isDragging ? Kirigami.Theme.highlightColor : Kirigami.Theme.separatorColor

    // "radius" rounds the corners of the rectangle. 2 px = slightly rounded.
    radius: 2

    // "scale" shrinks or enlarges the whole tile around its center point.
    // 1.0 = normal size, 0.94 = slightly smaller (pressed feel), 1.05 = slightly
    // larger (lifted/dragging feel). QML automatically re-renders when this changes.
    scale: isDragging ? 1.05 : (mouse.pressed ? 0.94 : 1.0)

    // ── BEHAVIOR (ANIMATION ON PROPERTY CHANGE) ───────────────────────────────
    // A "Behavior" watches a specific property and smoothly animates it every
    // time it changes, instead of jumping instantly to the new value.
    // Without this, pressing the tile would cause a jarring instant size jump.
    Behavior on scale {
        // "enabled" lets us turn the animation on/off at runtime.
        // If the user (or plasmoid setting) has disabled animations, we skip it.
        enabled: tile.animate

        // NumberAnimation interpolates a numeric value from its old to its new
        // value over a period of time.
        NumberAnimation {
            duration: 90                    // time in milliseconds for the transition
            easing.type: Easing.OutQuad     // starts fast, decelerates — feels snappy
        }
    }

    // ── HOVER WASH (HIGHLIGHT OVERLAY) ────────────────────────────────────────
    // This is a CHILD Rectangle layered on top of the tile's background.
    // In QML, children are painted OVER their parent — later children cover
    // earlier ones. This child is semi-transparent white (or theme hover color)
    // that appears when the mouse hovers over the tile, giving a brightness lift.
    Rectangle {
        // hover wash - subtle tint on colored tiles, theme hover color when native

        // "anchors.fill: parent" makes this rectangle exactly cover its parent
        // (the tile Rectangle). "anchors" is QML's layout system — instead of
        // hard-coding pixel positions, you describe relationships between edges.
        anchors.fill: parent

        // Must match the parent's radius so the overlay doesn't poke out of corners.
        radius: parent.radius

        // On native-style tiles use the system hover color; on colored tiles use
        // a plain white wash so any tile color gets a subtle brightening effect.
        color: nativeStyle ? Kirigami.Theme.hoverColor : "white"

        // "opacity" is a 0.0–1.0 transparency value. 0 = invisible, 1 = opaque.
        // We fade in the wash when the mouse enters, fade it out when it leaves.
        // "containsMouse" is a MouseArea property — it's true while the cursor
        // is over the mouse area (we reference "mouse", defined further below).
        opacity: mouse.containsMouse ? (nativeStyle ? 0.5 : 0.12) : 0

        // Animate opacity changes for a smooth fade instead of a hard flash.
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }

    // ── APP ICON ──────────────────────────────────────────────────────────────
    // Kirigami.Icon renders an icon from the current icon theme (e.g. Breeze).
    // You give it a name like "accessories-calculator" and it finds the right
    // image file at the right size automatically.
    Kirigami.Icon {
        id: icon   // referenced by the "iconSource" alias above

        // ── ANCHORS EXPLANATION ───────────────────────────────────────────────
        // QML's anchors system lets you attach an element's edges or center to
        // those of another element. The engine then keeps them locked together
        // even if the window is resized. Multiple anchor lines can be active at
        // once, but you must be careful not to create conflicting constraints.
        //
        // Here we use CONDITIONAL anchoring: depending on "isWide" and
        // "showLabel", we want the icon in completely different places:
        //   • Wide tile with label  → left-center (icon left, label right)
        //   • Square tile with label→ top-center   (icon top, label bottom)
        //   • Any tile, no label   → dead center
        //
        // Setting an anchor to "undefined" deactivates it — effectively saying
        // "don't constrain this edge."

        // Vertical center: only active on wide tiles (icon floats vertically centered).
        anchors.verticalCenter: isWide ? parent.verticalCenter : undefined

        // Center in parent: only when there is no label AND tile is not wide.
        anchors.centerIn: (!showLabel && !isWide) ? parent : undefined

        // Left edge: active when we need the icon on the left side.
        anchors.left: (showLabel || isWide) ? parent.left : undefined

        // Top edge: pin to top when the tile is square and has a label below.
        anchors.top: (!isWide && showLabel) ? parent.top : undefined

        // "anchors.margins" is a single shorthand that applies the same padding
        // on all active anchor edges. We scale the margin with the tile size so
        // the icon padding looks proportional no matter how large the tile is.
        anchors.margins: isWide ? Math.round(parent.height * 0.15) : (showLabel ? Math.round(parent.width * 0.12) : 0)

        // Icon size. Always square (height = width). Sized as a fraction of
        // the tile so it fills the space nicely regardless of tile dimensions.
        width: isWide ? Math.round(parent.height * 0.5) : (showLabel ? Math.round(parent.width * 0.4) : Math.round(parent.width * 0.5))
        height: width
    }

    // ── APP NAME LABEL ────────────────────────────────────────────────────────
    // PlasmaComponents3.Label is a Plasma-themed text element. It renders text
    // using the desktop font settings and adapts to light/dark themes.
    PlasmaComponents3.Label {
        id: label   // referenced by the "label" alias above

        // Hide the label entirely when showLabel is false (icon-only mode).
        visible: showLabel

        // Position the label. On wide tiles it sits to the right of the icon;
        // on square tiles it spans the full width at the bottom.
        anchors.left: isWide ? icon.right : parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom

        // Padding between the text and the tile edges, scaled to tile size.
        anchors.margins: isWide ? Math.round(parent.height * 0.1) : Math.round(parent.width * 0.08)

        // Use the computed textColor property defined at the top of this file.
        color: tile.textColor

        // Font size in pixels, scaled to the tile's smaller dimension so it
        // always looks proportional. Math.max(10, ...) ensures a minimum of
        // 10 px so text is never unreadably tiny.
        font.pixelSize: Math.max(10, Math.round((isWide ? parent.height : parent.width) * 0.11))

        // Allow the text to wrap onto multiple lines if it is too long.
        wrapMode: Text.WordWrap

        // Never show more than 2 lines — keeps the tile tidy.
        maximumLineCount: 2

        // If the text still doesn't fit after 2 lines, trim it and add "…"
        // at the RIGHT end. ElideRight is the standard convention for names.
        elide: Text.ElideRight
    }

    // ── MOUSE INTERACTION ─────────────────────────────────────────────────────
    // MouseArea is an INVISIBLE rectangle that captures pointer input (clicks,
    // hover, drag). It is placed on top of everything else (last child = topmost
    // in paint order) so it intercepts all mouse events over the tile.
    MouseArea {
        id: mouse   // referenced by the aliases and property bindings above

        // Stretch to cover the entire tile so any click anywhere on it is caught.
        anchors.fill: parent

        // "hoverEnabled: true" tells QML to track the mouse position even when
        // no button is pressed. This is needed for "containsMouse" to update and
        // for the hover wash and tooltip to work. It has a slight CPU cost, so it
        // defaults to false and must be opted in.
        hoverEnabled: true

        // By default MouseArea only reacts to the left button.
        // We add Qt.RightButton so right-clicks can trigger the context menu.
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        // "drag.threshold" — how many pixels the mouse must move while pressed
        // before QML considers it a DRAG rather than a CLICK. 8 px avoids
        // accidental drags from slightly shaky clicks.
        drag.threshold: 8

        // Change the cursor to a pointing hand when hovering, signaling to the
        // user that this element is clickable (like a web link).
        cursorShape: Qt.PointingHandCursor

        // ── CLICK HANDLER ─────────────────────────────────────────────────────
        // "onClicked" is a SIGNAL HANDLER — a block of JavaScript that runs
        // when the "clicked" signal fires. The parameter "mouseEvent" is an
        // object with details about the click (which button, x/y position, etc.).
        onClicked: mouseEvent => {
            // Distinguish left vs. right clicks and emit the appropriate signal
            // upward so the parent component can decide what to do.
            if (mouseEvent.button === Qt.RightButton) {
                // Broadcast right-click position — parent will show a menu here.
                tile.contextMenuRequested(mouseEvent.x, mouseEvent.y);
            } else {
                // Left click → tell the parent to launch the app.
                tile.activated();
            }
        }

        // ── TOOLTIP ───────────────────────────────────────────────────────────
        // PlasmaComponents3.ToolTip is an "attached property" — a set of extra
        // properties that Plasma grafts onto any Item, not just a dedicated
        // tooltip element. You access them with the "PlasmaComponents3.ToolTip."
        // prefix on the element you want the tooltip to appear for.

        // Show the tooltip only when: showTooltip is on, the mouse is over the
        // tile, we are NOT in the middle of a drag, and there is actual text.
        PlasmaComponents3.ToolTip.visible: tile.showTooltip && containsMouse && !tile.isDragging && tile.tooltipText.length > 0

        // The text content of the tooltip bubble.
        PlasmaComponents3.ToolTip.text: tile.tooltipText

        // How long (ms) the mouse must hover before the tooltip appears.
        // 500 ms is the standard "hover for half a second" convention.
        PlasmaComponents3.ToolTip.delay: 500
    }

    // ── RESIZE HANDLE ─────────────────────────────────────────────────────────
    // A small drag handle in the bottom-right corner that lets the user resize
    // the tile. It's an invisible "Item" (generic container with no visuals of
    // its own) that holds an icon and its own MouseArea.
    Item {
        id: resizeHandle

        // Pin to the bottom-right corner of the tile.
        anchors.right: parent.right
        anchors.bottom: parent.bottom

        // Size the handle relative to the KDE grid unit so it scales with
        // display DPI. "Kirigami.Units.gridUnit" is typically 18–20 px.
        width: Kirigami.Units.gridUnit * 1.5
        height: width

        // "z" is the stacking order. Higher z = painted on top of lower-z
        // siblings. 20 ensures the handle is always above other children.
        z: 20

        // Only show the handle when the mouse is near the tile OR the user
        // is actively dragging it — and never during a tile drag operation.
        visible: (mouse.containsMouse || resizeMouse.containsMouse || resizeMouse.drag.active) && !tile.isDragging

        // Note: "opacity" and "visible" are separate concepts in QML.
        // "visible: false" removes the item from input processing entirely.
        // "opacity: 0" makes it invisible but it still receives mouse events.
        // Here we animate opacity for a smooth fade, but also use visible so
        // the handle doesn't block mouse events when fully hidden.
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 100 } }

        // The visual resize icon (a scale/resize symbol from the icon theme).
        Kirigami.Icon {
            anchors.fill: parent
            anchors.margins: 2        // 2 px padding so the icon doesn't touch the edges
            source: "transform-scale" // icon name from the system icon theme
            opacity: 0.6              // slightly transparent so it doesn't dominate
        }

        // ── RESIZE MOUSE AREA ─────────────────────────────────────────────────
        // A second MouseArea just for the resize handle. It tracks drag motion
        // and translates pixel deltas into resizeDelta signals for the parent.
        MouseArea {
            id: resizeMouse
            anchors.fill: parent

            // Diagonal resize cursor — the standard hint for "drag to resize."
            cursorShape: Qt.SizeFDiagCursor
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton

            // We store where the drag STARTED so we can compute how far it has
            // moved on every subsequent position update.
            // "property real" declares a plain floating-point number property.
            property real startX: 0
            property real startY: 0

            // Record the initial position when the user first presses down.
            // "mouseEvent" is the event object; .x/.y are relative to this Item.
            onPressed: mouseEvent => {
                startX = mouseEvent.x;
                startY = mouseEvent.y;
            }

            // Called repeatedly as the mouse moves (with button held).
            // We emit resizeDelta with the distance moved since last recorded
            // start point. The parent accumulates these to grow/shrink the tile.
            onPositionChanged: mouseEvent => {
                if (pressed) {
                    tile.resizeDelta(mouseEvent.x - startX, mouseEvent.y - startY);
                }
            }

            // User released the button — resize session is over.
            // Signal the parent so it can snap to the grid and save the size.
            onReleased: {
                tile.resizeCommitted();
            }
        }
    }
}
