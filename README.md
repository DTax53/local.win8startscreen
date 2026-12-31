# Win8 Start Screen for KDE Plasma

A full-screen, tile-based application launcher for **KDE Plasma 6**, styled after the Windows 8 Start screen. Pin your apps as live-style tiles, organise them into named groups, and launch anything by simply typing.

> **Status:** works, but still somewhat unpolished. Expect rough edges.

<!-- Add a screenshot here, e.g. ![Start screen](docs/screenshot.png) -->

## Features

- **Full-screen Start screen** that opens from a panel button and closes when you click away or focus another window
- **Pinned tiles in named groups**: create groups, rename them in place, and drag tiles between them
- **Resizable tiles**: drag a tile's corner handle to change its size (1 or 2 cells per axis)
- **Pin and unpin from anywhere**: use the *Pin apps* drawer, the *Pin to Start* / *Unpin from Start* toggles, or the tile's own unpin button
- **All Apps view** with search, sortable **by name** (A–Z headers) or **by category**
- **Just start typing to search**, as on Windows 8
- **Power menu and user badge**: shows your name and avatar, with Lock, Log Out, Sleep, Restart and Shut Down
- **Horizontal scrolling** with the mouse wheel (optional)
- **Four tile colour modes**: follow your Plasma colour scheme, the classic Windows 8 palette, a single accent colour, or a flat native KDE style
- **Custom backdrop**: semi-transparent and blurred (like Application Dashboard), a solid colour, or a background image
- **Fast to open**: the installed-app list is indexed once and cached, then rebuilt only when `.desktop` files change

## Requirements

- KDE Plasma **6.0 or newer**
- `kpackagetool6` (included with Plasma) to install

The widget uses Plasma's Kicker application model (`org.kde.plasma.private.kicker`), which ships with `plasma-desktop`.

## Installation

Clone the repository and install it as a Plasma applet:

```bash
git clone https://github.com/DTax53/EightStartScreen.git
cd EightStartScreen
kpackagetool6 --type Plasma/Applet --install .
```

To update after pulling changes:

```bash
kpackagetool6 --type Plasma/Applet --upgrade .
```

To remove it:

```bash
kpackagetool6 --type Plasma/Applet --remove local.win8startscreen
```

If the widget doesn't show up straight away, restart the shell:

```bash
kquitapp6 plasmashell && kstart plasmashell
```

## Usage

1. Right-click your panel and choose **Add Widgets…**, then add **Win8 Start Screen**.
   Or right-click your existing Application Launcher and pick **Show Alternatives…** to swap it out, since the widget provides the launcher role.
2. Click the panel button to open the Start screen.
3. The screen starts **empty**. Open the **Pin apps** drawer, or go to **All apps** and use *Pin to Start*, to add tiles.
4. Arrange tiles by dragging them, and resize them with the corner handle. Use **New group** to start a new section and click a group's name to rename it.
5. Just start typing to search your apps.

## Settings

Right-click the panel button and choose **Configure…** to adjust:

| Setting | Description |
| --- | --- |
| Menu icon | Pick a system or app icon, or choose a custom image (reset available) |
| Background | Semi-transparent blurred backdrop, custom colour, or background image |
| Scrolling | Scroll horizontally, Windows 8 style |
| Tile colours | Plasma colour scheme / classic Windows 8 palette / single accent colour / native KDE style |
| Accent colour | Colour used in single-accent mode (default `#2D89EF`) |
| Rows / Columns | Grid size (labelled *Rows* when horizontal scrolling is on) |
| Minimum tile size | Tile size in px (default 110) |
| Tile spacing | Gap between tiles in px (default 8) |
| Labels | Show app names on tiles |
| Tooltips | Show the generic name or description on hover |
| App name format | Name, Generic name, Name (Generic name) or Generic name (Name) |
| Animation | Animate tiles on press |

Your pinned layout is saved as JSON in the widget's `tileLayout` setting.

## Project structure

```
.
├── metadata.json                    # Plasma package metadata (id: local.win8startscreen)
└── contents
    ├── config
    │   ├── config.qml               # Registers the settings page
    │   └── main.xml                 # Settings schema and defaults
    └── ui
        ├── main.qml                 # Root PlasmoidItem and cached app index (Kicker model)
        ├── CompactRepresentation.qml# The panel button
        ├── FullRepresentation.qml   # The Start screen: tiles, groups, search, drag and drop, power menu
        ├── Tile.qml                 # A single tile
        ├── AllProgramsView.qml      # The All Apps list (by name / by category)
        └── configGeneral.qml        # The settings page
```

## License

Released under the **GPL-3.0-or-later**, as declared in `metadata.json`.

## Author

Daniel, [@DTax53](https://github.com/DTax53)
