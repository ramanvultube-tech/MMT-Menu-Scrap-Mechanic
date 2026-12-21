# MMT Menu

MMT Menu is an unofficial Windows mod for the Scrap Mechanic Tile Maker and World Builder. It adds terrain tools, custom sizes, animation previews, playtesting and tools for Custom Game authors.

## Compatibility

This beta targets the Windows editors bundled with Scrap Mechanic 1.1.0.917. The installer checks the original files before applying changes. Back up your projects and close the editors and Mod Tool first. Use OFF before updating the game. A game update may require a new MMT build.

See [feature notes](README.txt) and the [cutscene trigger guide](source/cutscene-demo/Trigger-guide.txt).

## Standalone installer

Run MMT Menu Setup.exe from the Windows distribution. Close Mod Tool, both editors and any open menu first. The unsigned installer requests administrator access and uses Program Files/SM Tile maker mod. It offers a desktop shortcut. Existing installations at that path are updated in place. If that path is a junction, Windows writes to its target.

A red World height brush label with the tooltip "MMT Dependent!" means the saved elevations require the MMT terrain script or equivalent Custom Game support during gameplay. The menu window can stay closed. Custom dimensions use native bounds, though the desert border can look different without MMT.

## Building the editor extensions

Use Windows x64, Python 3.12, Zig 0.17.1 on PATH, Windows PowerShell 5.1 and the .NET Framework 4 compiler. Start with clean game files. From the repository root run

    python -m pip install -r requirements.txt
    python build.py "C:\Path\To\Scrap Mechanic"

The build copies both original editors into an ignored working directory, compiles the extensions and checks 256 Tile Maker configurations and 8 World Builder configurations. It also builds MMT Menu.exe. Compiler metadata can change the binary hashes between builds. Keep each generated manifest with its matching binary.

Run the optional offline checks after building with the following command. The script runs both simulated camera suites, checks Windows PowerShell syntax, compiles the tile scanners and runs the launcher self-check.

    powershell.exe -NoProfile -File .\CheckBuild.ps1 "C:\Path\To\Scrap Mechanic"

## Additional resources

The editor extensions build from this repository and an unmodified game installation. The following optional resources are excluded from Git.

- Tile and world playtests require the matching MMT runtime's `playtest/EmptyPlaytest.db`. Without it the menu disables both options. Avoid substituting a personal save.
- The additional icon atlas in playtest/RenderedIcons (IconMap.xml and IconMap.png) is optional. Playtests also read the installed game's icon maps.
- Scan uses asset-converter/Blank.tile to create a conversion tile automatically. Without that template, create KIN_CONVERT_TOOL in your Custom Game, place the assets, save as .tile, and run Scan.

## Building Setup

After building the menu and adding any optional resources, run the following command from the repository root.

    python BuildSetup.py

The dist folder will contain the ZIP and MMT Menu Setup.exe. The installer embeds the ZIP and verifies its checksum before installation. Run the installer with --check to verify extraction without applying changes.

## Installation and upgrades

Turn MMT off in the previous installation before installing a different build, including one compiled locally. Keep backups. To revert, use OFF and Apply settings before removing the menu folder. The changes you explicitly install in Custom Game projects remain in those projects.

Run Install MMT Menu.cmd after building. Open the installed MMT Menu.exe and select features under Parameters. The installer requests administrator access to update the editors. Test on copies of your projects.

## License

The MIT license covers original MMT code. Scrap Mechanic and its assets belong to their respective owners. This project is independent of Axolot Games.
