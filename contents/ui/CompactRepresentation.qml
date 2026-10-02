import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami

// CompactRepresentation is the visual element shown inside the KDE Plasma panel (taskbar).
// It acts as the Start Button that the user clicks to open or close the full Start Screen.
MouseArea {
    id: compact

    // Reference to the root PlasmoidItem in main.qml.
    // In Plasma 6, 'plasmoid.expanded' was removed from the C++ Applet context;
    // toggling the window open/closed is now done on the PlasmoidItem (root.expanded).
    property var plasmoidItem: null

    hoverEnabled: true

    // Layout sizing hints for the KDE panel:
    // Plasma panels can be horizontal or vertical, and user-resizable.
    // These implicit and Layout properties tell Plasma how much space this icon needs.
    implicitWidth: Kirigami.Units.iconSizes.medium
    implicitHeight: Kirigami.Units.iconSizes.medium

    Layout.minimumWidth: Kirigami.Units.iconSizes.small
    Layout.minimumHeight: Kirigami.Units.iconSizes.small
    Layout.preferredWidth: Kirigami.Units.iconSizes.medium
    Layout.preferredHeight: Kirigami.Units.iconSizes.medium

    // The icon itself:
    // Uses Kirigami.Icon, which handles system icon theme lookup (SVG/PNG/breeze icons),
    // DPI scaling, and active hover animations.
    Kirigami.Icon {
        anchors.fill: parent
        anchors.margins: Math.round(parent.height * 0.15)
        source: Plasmoid.icon
        active: compact.containsMouse // Light up icon when mouse hovers over it
    }

    // Toggle opening/closing the Start screen on click.
    onClicked: {
        if (plasmoidItem) {
            plasmoidItem.expanded = !plasmoidItem.expanded;
        } else if (typeof root !== "undefined" && root) {
            root.expanded = !root.expanded;
        } else if (typeof plasmoid !== "undefined" && plasmoid) {
            plasmoid.expanded = !plasmoid.expanded;
        }
    }
}
