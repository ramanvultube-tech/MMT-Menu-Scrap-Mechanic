# MMT Menu releases

## v1.0.0

First stable release for Windows x64 and Scrap Mechanic 1.1.0.917.

- Tile Maker terrain, level and edge brushes, custom size, extra VT material sets, favourites repair, startup cache and kinematic preview.
- World Builder height brush and custom dimensions.
- Custom Game asset conversion and cinematic node installer with optional in-game playback.
- Standalone Windows setup, compatibility checks, backup restoration and uninstall through Windows Settings.

- Combined camera and kinematic playback, native Ground and VT menus, rectangular tile fixes and improved playtest imports.
- Setup generates the playtest save, stock icon atlas and blank conversion tile locally.

### Limitations

- This build targets exact editor files. Later Steam builds may require another release.
- The new World Builder material menus still need a live visual check.
- World height edits require the runtime terrain helper. The menu window can stay closed.
- The installer is unsigned. Tests covered offline editor configurations, setup extraction and simulated installation and removal. Independent live gameplay testing is still needed.
