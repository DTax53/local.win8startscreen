/*
 * configGeneral.qml — "General" settings page for the Win8 Start Screen Plasmoid
 *
 * ─── WHAT IS QML? ────────────────────────────────────────────────────────────
 * QML (Qt Modeling Language) is a declarative language for building user
 * interfaces. Instead of writing step-by-step instructions, you *describe*
 * what the UI looks like and how it behaves. Items are nested inside each
 * other, forming a tree — like HTML, but for desktop apps.
 *
 * ─── WHAT IS A PLASMOID? ─────────────────────────────────────────────────────
 * A Plasmoid is a KDE Plasma widget (applet). Each Plasmoid can have a
 * settings dialog, and that dialog is made up of "config pages" — this file
 * is one such page, the "General" page.
 *
 * ─── WHAT ARE IMPORTS? ───────────────────────────────────────────────────────
 * "import" statements bring in libraries of pre-built components, just like
 * #include in C++ or import in Python. The "as Kirigami" part gives the
 * library a short alias so you can write "Kirigami.Something" instead of the
 * full path.
 */

// QtQuick: the core QML library. Provides base types like Item, Rectangle,
// MouseArea, etc. — the building blocks of every QML UI.
import QtQuick

// QtQuick.Controls: provides standard UI widgets styled to match the desktop
// theme — Button, CheckBox, ComboBox, SpinBox, TextField, Label, etc.
// The "as QQC2" alias means we refer to them as QQC2.Button, QQC2.CheckBox…
import QtQuick.Controls as QQC2

// QtQuick.Dialogs: provides dialog windows such as FileDialog (file picker)
// and ColorDialog (colour picker) that open as separate modal windows.
import QtQuick.Dialogs

// QtQuick.Layouts: provides layout containers (RowLayout, ColumnLayout,
// GridLayout) that automatically arrange and resize their children. Much
// easier than setting x/y positions manually.
import QtQuick.Layouts

// Kirigami: KDE's own UI framework built on top of QtQuick. It provides
// higher-level, Plasma-styled components like FormLayout, Heading, Icon, etc.
import org.kde.kirigami as Kirigami

// KIconThemes: KDE's icon-theme library. Provides IconDialog, a special
// dialog that lets the user browse and choose any icon from the system
// icon theme or installed application icons.
import org.kde.iconthemes as KIconThemes

/*
 * ─── ROOT ELEMENT: Kirigami.FormLayout ───────────────────────────────────────
 * Every QML file has exactly one "root element" — the outermost item that
 * contains everything else.
 *
 * Kirigami.FormLayout is a layout designed specifically for settings pages.
 * It arranges widgets in a two-column grid: labels on the left, controls on
 * the right — just like most desktop preference dialogs. Child items opt into
 * this by setting the attached property "Kirigami.FormData.label".
 *
 * The Plasma settings framework automatically instantiates this component and
 * connects it to the Plasmoid's configuration storage.
 */
Kirigami.FormLayout {
    /*
     * "id" gives this element a unique name within the file. Other QML items
     * can reference it by this name (e.g. "page.cfg_accentColor"). The id is
     * only visible inside this file — it is not a global identifier.
     */
    id: page

    /*
     * ─── cfg_ PROPERTIES: THE SETTINGS BRIDGE ────────────────────────────────
     *
     * Any property whose name starts with "cfg_" is AUTOMATICALLY connected
     * to the Plasmoid's persistent configuration system. You don't have to
     * write any load/save code — Plasma does it for you:
     *
     *   • When the settings dialog opens, Plasma reads the saved value from
     *     ~/.config/… and writes it into the cfg_ property.
     *   • When the user clicks "OK" or "Apply", Plasma reads the cfg_ property
     *     back and saves it to disk.
     *
     * "property alias" is a QML feature that makes a property here act as a
     * transparent window (alias) to a property on another item. For example:
     *
     *   property alias cfg_columns: columnsSpin.value
     *
     * …means cfg_columns IS columnsSpin.value — reading or writing
     * cfg_columns is exactly the same as reading or writing columnsSpin.value.
     * This is how Plasma can set/get the SpinBox value without knowing the
     * SpinBox exists.
     *
     * The name after "cfg_" must exactly match the key name in the Plasmoid's
     * config schema (usually defined in a file called config.xml).
     */

    // Alias to the ComboBox's currentIndex (which option is selected).
    // Saved as an integer (0 = first option, 1 = second option, …).
    property alias cfg_tileColorMode: colorModeCombo.currentIndex

    // Alias to the SpinBox's value — how many columns (or rows) to show.
    property alias cfg_columns: columnsSpin.value

    // Alias to the tile size SpinBox — minimum tile size in pixels.
    property alias cfg_tileSize: tileSizeSpin.value

    // Alias to the tile spacing SpinBox — gap between tiles in pixels.
    property alias cfg_tileSpacing: spacingSpin.value

    // Alias to the CheckBox's checked state — true if labels are shown.
    property alias cfg_showLabels: showLabelsCheck.checked

    // Alias to the ComboBox's currentIndex — how app names are displayed.
    property alias cfg_appNameFormat: appNameCombo.currentIndex

    // Alias to the CheckBox's checked state — true if tile animation is on.
    property alias cfg_animateTiles: animateCheck.checked

    // Alias to the CheckBox's checked state — true if background is transparent.
    property alias cfg_transparentBackground: transparentCheck.checked

    // Alias to the CheckBox's checked state — true if scrolling is horizontal.
    property alias cfg_scrollHorizontal: horizontalCheck.checked

    // Aliases to TextField's text property — stores icon name/path as a string.
    property alias cfg_menuIcon: iconNameField.text

    // Alias for the background colour string (e.g. "#1D1D1D").
    property alias cfg_menuBgColor: bgColorField.text

    // Alias for the background image file path string.
    property alias cfg_menuBgImage: bgImageField.text

    /*
     * This cfg_ property is declared directly (not as an alias) because
     * "color" is a special QML value type (not a simple string or int).
     * Plasma will still auto-sync it — the difference is that we store the
     * value here on "page" itself rather than aliasing to a child control.
     * The default value "#2D89EF" is the classic Windows 8 blue accent colour.
     */
    property color cfg_accentColor: "#2D89EF"

    // ─── PAGE HEADING ─────────────────────────────────────────────────────────

    /*
     * Kirigami.Heading renders a larger, bold title text — like an <h1> in HTML.
     * "level: 1" means the largest heading size (1 is biggest, 5 is smallest).
     *
     * "Kirigami.FormData.isSection: true" is an *attached property* — a
     * property that Kirigami.FormLayout reads from its children to know how
     * to treat them. Setting isSection: true tells the layout to display
     * this child as a full-width section header spanning both columns,
     * rather than a label+control pair.
     *
     * i18n() is the KDE internationalisation function. It marks the string
     * for translation and returns the translated version at runtime. Always
     * use i18n() for any text the user will see.
     */
    Kirigami.Heading {
        text: i18n("General")
        level: 1
        Kirigami.FormData.isSection: true
    }

    // ─── MENU ICON SELECTOR ───────────────────────────────────────────────────

    /*
     * RowLayout arranges its children in a horizontal row, left to right.
     * Children can use "Layout.preferredWidth" and similar attached properties
     * to control their size. RowLayout automatically adjusts spacing when the
     * window is resized.
     *
     * "Kirigami.FormData.label" is another attached property read by
     * Kirigami.FormLayout. It sets the text that appears in the left column
     * (the label) next to this control. Without it, FormLayout would not
     * know what label to show.
     *
     * Kirigami.Units.smallSpacing is a theme-defined small gap value (a few
     * pixels). Using Units instead of hard-coded numbers means the UI scales
     * correctly on high-DPI screens and respects user font size preferences.
     */
    RowLayout {
        Kirigami.FormData.label: i18n("Menu icon:")
        spacing: Kirigami.Units.smallSpacing

        /*
         * QQC2.Button is a standard clickable button.
         *
         * "padding" adds internal whitespace between the button border and its
         * content. Here we use the theme's smallSpacing value.
         *
         * QQC2.ToolTip is an *attached object* — a helper object that Plasma
         * automatically attaches to every QQC2 control. Setting .text and
         * .visible: hovered makes a tooltip appear when the mouse hovers.
         *
         * "contentItem" replaces the default button label with a custom item.
         * Here we put a Kirigami.Icon and a QQC2.Label side by side, so the
         * button shows both the icon image and its name.
         */
        QQC2.Button {
            id: iconPreviewButton
            padding: Kirigami.Units.smallSpacing
            QQC2.ToolTip.text: i18n("Click to choose an application or system icon")
            QQC2.ToolTip.visible: hovered  // "hovered" is a built-in Button property — true when the mouse is over it

            /*
             * contentItem: the visual content rendered inside the button.
             * By assigning a custom item here, we override the default
             * text-only button appearance.
             */
            contentItem: RowLayout {
                spacing: Kirigami.Units.smallSpacing

                /*
                 * Kirigami.Icon renders a system icon by name (e.g. "start-here-kde")
                 * OR by file path. It automatically picks the right size/theme variant.
                 *
                 * The "|| " operator here means: use iconNameField.text if it's not
                 * empty, otherwise fall back to "start-here-kde".
                 *
                 * Layout.preferredWidth/Height tell the RowLayout how large to make
                 * this icon. Kirigami.Units.iconSizes.medium is a theme-aware size
                 * (typically 22–32 px depending on DPI).
                 */
                Kirigami.Icon {
                    source: iconNameField.text || "start-here-kde"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                }

                /*
                 * QQC2.Label renders read-only text.
                 *
                 * Layout.maximumWidth caps the label's width so long icon names
                 * don't stretch the button too wide.
                 *
                 * elide: Text.ElideRight means that if the text is too long for
                 * the available width, it is cut short and "…" is appended.
                 */
                QQC2.Label {
                    text: iconNameField.text || "start-here-kde"
                    Layout.maximumWidth: Kirigami.Units.gridUnit * 9
                    elide: Text.ElideRight
                }
            }

            /*
             * onClicked is a *signal handler*. In QML, signals are events
             * (mouse clicks, key presses, value changes…). Signal handlers
             * are named "on" + the signal name with a capital first letter.
             *
             * Here, clicking this button activates the Loader (see below),
             * which in turn creates and shows the icon-picker dialog.
             */
            onClicked: iconDialogLoader.active = true
        }

        /*
         * A second button that also opens the icon picker dialog.
         * "icon.name" sets the small icon displayed inside the button
         * alongside its text label. Icon names are from the system icon theme.
         */
        QQC2.Button {
            text: i18n("Choose Icon…")
            icon.name: "preferences-desktop-icons"
            onClicked: iconDialogLoader.active = true
            QQC2.ToolTip.text: i18n("Select from system icon theme or installed applications")
            QQC2.ToolTip.visible: hovered
        }

        /*
         * Opens a file picker dialog (iconFileDialog, defined below) so the
         * user can choose any image file from their filesystem as the icon.
         * "document-open" is a standard system icon name for "open file".
         */
        QQC2.Button {
            text: i18n("Custom Image…")
            icon.name: "document-open"
            onClicked: iconFileDialog.open()  // .open() tells the FileDialog to appear
            QQC2.ToolTip.text: i18n("Choose an external image file")
            QQC2.ToolTip.visible: hovered
        }

        /*
         * A reset button that becomes visible only when the icon has been
         * changed away from the default. "visible" is a boolean property
         * every QML item has — setting it to false hides the item completely
         * (it still exists in memory but is not drawn or interactable).
         *
         * The expression "iconNameField.text !== 'start-here-kde'" is
         * evaluated reactively: whenever iconNameField.text changes, QML
         * automatically re-evaluates this expression and updates "visible".
         * This is called *property binding* — a core QML concept.
         */
        QQC2.Button {
            text: i18n("Reset")
            icon.name: "edit-undo"
            visible: iconNameField.text !== "start-here-kde"
            onClicked: iconNameField.text = "start-here-kde"
            QQC2.ToolTip.text: i18n("Reset to default icon")
            QQC2.ToolTip.visible: hovered
        }

        /*
         * QQC2.TextField is a single-line text input box.
         * This one is hidden (visible: false) — it acts purely as a data store
         * for the currently selected icon name/path. Other controls read and
         * write its .text property. Hiding it keeps the UI clean while still
         * having a convenient place to hold the value that the cfg_ alias
         * (cfg_menuIcon) points to.
         */
        QQC2.TextField {
            id: iconNameField
            visible: false
        }
    }

    /*
     * ─── LOADER: Lazy Creation of Expensive Components ────────────────────────
     *
     * A Loader is a QML component that can create (or destroy) another
     * component on demand. Instead of creating the IconDialog at startup
     * (which costs memory and time), we set "active: false" initially —
     * the dialog doesn't exist yet.
     *
     * When the user clicks "Choose Icon…", we set "active = true", the Loader
     * instantiates the component defined in "sourceComponent", and the dialog
     * appears. When the dialog closes, we set "active = false" again, which
     * destroys the dialog and frees its resources.
     *
     * This pattern is called *lazy loading* and is important for keeping
     * Plasmoids fast and memory-efficient.
     */
    Loader {
        id: iconDialogLoader
        active: false  // Start inactive — the dialog does not exist yet

        /*
         * sourceComponent defines what to create when active becomes true.
         * KIconThemes.IconDialog is a KDE dialog window that shows all
         * available system and application icons for the user to browse.
         */
        sourceComponent: KIconThemes.IconDialog {
            visible: true           // Show the dialog immediately when created
            modality: Qt.WindowModal  // Modal: blocks interaction with the parent window while open

            /*
             * onIconNameChanged: fired whenever the user selects an icon.
             * "iconName" is a property of IconDialog that holds the name of
             * the currently selected icon. We copy it into our hidden
             * TextField so the cfg_ alias picks it up.
             */
            onIconNameChanged: {
                iconNameField.text = iconName
            }

            /*
             * onVisibleChanged: fired whenever the dialog's visibility changes.
             * When the user closes the dialog (visible becomes false), we
             * deactivate the Loader, which destroys the dialog object and
             * releases its memory.
             */
            onVisibleChanged: {
                if (!visible) {
                    iconDialogLoader.active = false
                }
            }
        }
    }

    /*
     * FileDialog opens the operating system's native "Open File" window.
     * "title" sets the dialog's title bar text.
     * "nameFilters" is a list of file type filters shown in the dialog —
     * each string describes a group of file extensions.
     *
     * onAccepted: fired when the user picks a file and clicks Open.
     * "selectedFile" is a URL (e.g. file:///home/user/pic.png).
     * We call .toString() to convert it to a plain string for storage.
     */
    FileDialog {
        id: iconFileDialog
        title: i18n("Choose a custom icon image")
        nameFilters: [i18n("Images (*.png *.svg *.svgz *.xpm *.jpg)")]
        onAccepted: iconNameField.text = selectedFile.toString()
    }

    // ─── BACKGROUND SETTINGS ──────────────────────────────────────────────────

    /*
     * QQC2.CheckBox is a tick-box control. Its key property is "checked"
     * (true = ticked, false = unticked). We alias cfg_transparentBackground
     * to this CheckBox's .checked so Plasma can read/write the setting.
     *
     * Kirigami.FormData.label places "Background:" in the left column,
     * and the checkbox itself appears in the right column.
     */
    QQC2.CheckBox {
        id: transparentCheck
        Kirigami.FormData.label: i18n("Background:")
        text: i18n("Semi-transparent, blurred (like Application Dashboard)")
    }

    /*
     * A RowLayout for the custom background colour picker.
     * It contains a colour swatch (Rectangle), a text field for hex input,
     * a Pick button, and a Clear button — all in one horizontal row.
     */
    RowLayout {
        Kirigami.FormData.label: i18n("Custom background color:")
        spacing: Kirigami.Units.smallSpacing

        /*
         * Rectangle is one of the most basic QML visual items. It draws a
         * filled rectangle with an optional border and rounded corners.
         *
         * Here it acts as a "colour swatch" — a small preview box that shows
         * the currently entered background colour.
         *
         * Kirigami.Units.gridUnit is the base unit for sizing (roughly the
         * height of one line of text). Multiples of gridUnit keep sizing
         * consistent across different screen DPIs.
         *
         * "radius: 2" rounds the corners slightly (in pixels).
         *
         * The "color" property uses a conditional (ternary) expression:
         *   condition ? value_if_true : value_if_false
         * If bgColorField has text, use that colour; otherwise show transparent.
         *
         * Kirigami.Theme.disabledTextColor is a theme colour variable — using
         * theme colours instead of hard-coded values means the UI looks right
         * in both light and dark themes.
         */
        Rectangle {
            width: Kirigami.Units.gridUnit * 2
            height: Kirigami.Units.gridUnit
            radius: 2
            color: bgColorField.text.length > 0 ? bgColorField.text : "transparent"
            border.color: Kirigami.Theme.disabledTextColor

            /*
             * MouseArea is an invisible item that detects mouse events
             * (clicks, hovers, drags) within a region. "anchors.fill: parent"
             * makes it cover its parent Rectangle entirely, so clicking
             * anywhere on the swatch opens the colour picker dialog.
             */
            MouseArea {
                anchors.fill: parent
                onClicked: bgColorDialog.open()
            }
        }

        /*
         * A TextField where the user can also type a colour hex code directly
         * (e.g. "#1D1D1D"). "Layout.preferredWidth" tells the RowLayout to
         * try to give this field a specific width (8 grid units wide).
         *
         * "placeholderText" is the greyed-out hint shown when the field is empty.
         */
        QQC2.TextField {
            id: bgColorField
            Layout.preferredWidth: Kirigami.Units.gridUnit * 8
            placeholderText: i18n("e.g. #1D1D1D  (empty = default)")
        }

        // Opens the colour picker dialog.
        QQC2.Button {
            text: i18n("Pick…")
            onClicked: bgColorDialog.open()
        }

        // Clears the text field, which resets to the default background.
        QQC2.Button {
            text: i18n("Clear")
            onClicked: bgColorField.text = ""
        }
    }

    /*
     * ColorDialog opens the system's native colour-picker window.
     *
     * "selectedColor" is the initial colour shown when the dialog opens.
     * If the field has text, parse it as a colour; otherwise use the
     * current theme's background colour as the starting value.
     *
     * onAccepted: when the user confirms a colour, we convert it to a
     * string (e.g. "#ff1d1d1d") and store it in the TextField.
     */
    ColorDialog {
        id: bgColorDialog
        selectedColor: bgColorField.text.length > 0 ? bgColorField.text : Kirigami.Theme.backgroundColor
        onAccepted: bgColorField.text = selectedColor.toString()
    }

    /*
     * A RowLayout for choosing a background image file.
     * Contains a TextField showing the file path, a Browse button, and a Clear button.
     */
    RowLayout {
        Kirigami.FormData.label: i18n("Background image:")
        spacing: Kirigami.Units.smallSpacing

        /*
         * A wider text field (16 grid units) to accommodate long file paths.
         * The cfg_menuBgImage alias points to this field's .text property.
         */
        QQC2.TextField {
            id: bgImageField
            Layout.preferredWidth: Kirigami.Units.gridUnit * 16
            placeholderText: i18n("Image file path (empty = none)")
        }

        // Opens a file picker for background images.
        QQC2.Button {
            text: i18n("Browse…")
            onClicked: bgImageDialog.open()
        }

        // Clears the image path — removes the custom background image.
        QQC2.Button {
            text: i18n("Clear")
            onClicked: bgImageField.text = ""
        }
    }

    // A separate FileDialog for picking background images (different name filters).
    FileDialog {
        id: bgImageDialog
        title: i18n("Choose a background image")
        nameFilters: [i18n("Images (*.png *.jpg *.jpeg *.webp *.svg *.svgz)")]
        onAccepted: bgImageField.text = selectedFile.toString()
    }

    // ─── SCROLLING ────────────────────────────────────────────────────────────

    /*
     * A CheckBox for toggling the scroll direction of the tile grid.
     * When checked (horizontalCheck.checked == true), the grid scrolls
     * left/right (Windows 8 style) instead of up/down.
     *
     * Note: other controls below read "horizontalCheck.checked" to change
     * their own labels (e.g. "Columns:" vs "Rows:"). This is property
     * binding — they automatically update whenever this checkbox changes.
     */
    QQC2.CheckBox {
        id: horizontalCheck
        Kirigami.FormData.label: i18n("Scrolling:")
        text: i18n("Scroll horizontally (Windows 8 style)")
    }

    // ─── TILE COLOURS ─────────────────────────────────────────────────────────

    /*
     * QQC2.ComboBox is a drop-down selector. The user clicks it to reveal a
     * list of options and picks one. The selected option's position in the
     * list is stored as "currentIndex" (0 = first item, 1 = second, …).
     *
     * "model" is the data source for the drop-down — here it's a simple
     * JavaScript array of strings. Each string becomes one menu item.
     *
     * cfg_tileColorMode is aliased to colorModeCombo.currentIndex, so Plasma
     * saves/restores which colour mode is selected as an integer.
     */
    QQC2.ComboBox {
        id: colorModeCombo
        Kirigami.FormData.label: i18n("Tile colors:")
        model: [
            i18n("Follow Plasma color scheme"),
            i18n("Classic Windows 8 palette"),
            i18n("Single accent color"),
            i18n("Native KDE style (flat, theme-colored)")
        ]
    }

    /*
     * The accent colour picker row — only shown when "Single accent color"
     * is selected (index 2) in the colour mode ComboBox.
     *
     * "visible: colorModeCombo.currentIndex === 2" is a property binding:
     * whenever the ComboBox selection changes, QML re-evaluates this
     * expression and shows/hides this row automatically. No event handlers
     * or if-statements needed — this is the declarative power of QML.
     */
    RowLayout {
        Kirigami.FormData.label: i18n("Accent color:")
        visible: colorModeCombo.currentIndex === 2

        /*
         * A colour swatch Rectangle for the accent colour.
         * "page.cfg_accentColor" accesses the cfg_ property declared at the
         * top of this file on the root element (id: page). Because cfg_ is
         * of type "color", QML can use it directly as a rectangle fill colour.
         */
        Rectangle {
            width: Kirigami.Units.gridUnit * 2
            height: Kirigami.Units.gridUnit
            radius: 2
            color: page.cfg_accentColor
            border.color: Kirigami.Theme.disabledTextColor

            MouseArea {
                anchors.fill: parent
                onClicked: accentDialog.open()
            }
        }

        // Button to open the accent colour picker dialog.
        QQC2.Button {
            text: i18n("Change…")
            onClicked: accentDialog.open()
        }
    }

    /*
     * The colour dialog for picking the accent colour.
     * Unlike the background colour dialog, onAccepted writes directly to
     * "page.cfg_accentColor" (which is a QML "color" type, not a string).
     * "selectedColor" is the color value returned by the dialog.
     */
    ColorDialog {
        id: accentDialog
        selectedColor: page.cfg_accentColor
        onAccepted: page.cfg_accentColor = selectedColor
    }

    // ─── GRID DIMENSIONS ──────────────────────────────────────────────────────

    /*
     * QQC2.SpinBox is a number input with up/down arrow buttons.
     * Key properties:
     *   from     — minimum allowed value
     *   to       — maximum allowed value
     *   stepSize — how much each click of the arrows changes the value
     *              (defaults to 1 if not specified)
     *   value    — the current number (aliased to cfg_columns)
     *
     * The label changes dynamically between "Rows:" and "Columns:" depending
     * on whether horizontal scrolling is active — another example of property
     * binding: the label expression is re-evaluated whenever horizontalCheck
     * changes state.
     */
    QQC2.SpinBox {
        id: columnsSpin
        Kirigami.FormData.label: horizontalCheck.checked ? i18n("Rows:") : i18n("Columns:")
        from: 3
        to: 16
    }

    /*
     * SpinBox for the minimum tile size in pixels.
     * stepSize: 2 means the arrows increment/decrement by 2 px at a time
     * (useful since tiles often look better at even pixel sizes).
     */
    QQC2.SpinBox {
        id: tileSizeSpin
        Kirigami.FormData.label: i18n("Minimum tile size (px):")
        from: 48
        to: 240
        stepSize: 2
    }

    // SpinBox for the gap (spacing) between tiles, in pixels.
    QQC2.SpinBox {
        id: spacingSpin
        Kirigami.FormData.label: i18n("Tile spacing (px):")
        from: 0
        to: 32
    }

    // ─── LABELS & TOOLTIPS ────────────────────────────────────────────────────

    // CheckBox to toggle whether app name labels are drawn on top of each tile.
    QQC2.CheckBox {
        id: showLabelsCheck
        Kirigami.FormData.label: i18n("Labels:")
        text: i18n("Show app names on tiles")
    }

    // CheckBox to toggle whether hovering a tile shows a tooltip with the app's
    // generic description (e.g. "Web Browser" instead of just "Firefox").
    QQC2.CheckBox {
        id: tooltipsCheck
        Kirigami.FormData.label: i18n("Tooltips:")
        text: i18n("Show generic name/description on hover")
    }

    /*
     * ComboBox for choosing how an application's name is displayed on its tile.
     * Options let the user prefer the short name, the generic type name, or a
     * combination of both. Saved as an integer index via cfg_appNameFormat.
     */
    QQC2.ComboBox {
        id: appNameCombo
        Kirigami.FormData.label: i18n("App name format:")
        model: [
            i18n("Name"),
            i18n("Generic name"),
            i18n("Name (Generic name)"),
            i18n("Generic name (Name)")
        ]
    }

    // ─── ANIMATION ────────────────────────────────────────────────────────────

    /*
     * CheckBox for enabling/disabling the press animation on tiles.
     * When checked, tapping a tile triggers a visual animation
     * (e.g. a scale-down "bounce") before launching the app.
     */
    QQC2.CheckBox {
        id: animateCheck
        Kirigami.FormData.label: i18n("Animation:")
        text: i18n("Animate tiles on press")
    }
}
