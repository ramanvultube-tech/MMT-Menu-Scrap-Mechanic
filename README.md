# MMT Menu

MMT Menu is an unofficial mod for the Scrap Mechanic Tile Maker and World Builder. It aims to add QOL features to both editors that could improve you work.

**Windows x64 В· Scrap Mechanic 1.1.0.917 В· 1.0.1**

[Download the Windows installer](https://github.com/ramanvultube-tech/MMT-Menu-Scrap-Mechanic/releases/download/v1.0.1/MMT-Menu-Setup.exe) В· [Release notes and checksums](https://github.com/ramanvultube-tech/MMT-Menu-Scrap-Mechanic/releases/tag/v1.0.1) В· [Report a problem](https://github.com/ramanvultube-tech/MMT-Menu-Scrap-Mechanic/issues/new/choose)

Setup prepares tile and world playtesting automatically. **Updating an existing installation?** Close both editors and Mod Tool. Switch MMT off, apply settings to restore the original files, then close MMT before running Setup. Re-enable your settings afterward.

## Features

Terrain edge mover - Pressing alt lets you scale terrains edge, no more streching!  
Animation preview - Adds a few buttons that let you preview you kinematic/cinematic animation  
Custom tile size - Lets you customise how big the tile will be, it can be long too!  
Tile playtest - Lets you playtest your tiles, loads pretty fast too!  
Fast load - Makes the tile maker skip missing assets, effects and others, makes it load quite fast!  
Level brush - Pick a height below and when painting with it, it will raise/lower the terrain to the chosen height  
Favourites fix - Reoppening the editor no longer resets the favourites tab  
All VT material sets - brings back the hidden Voxel Terrain material sets  
World height brush - lets you scale worlds terrain like in tile editor, doesnt work without MMT!  
World playtest - lets you playtest the worlds like tiles  
Custom world size - lets you set a worlds size like tiles  
  
Asset to kinematics - choose a custom game, first time it will install a tile, everything in that tile will be converted to kinematics after choosing the same custom game again  
Cinematic editor - choose a custom game, it will install a node that can be changed like a kinematic or even activated, exept it moves your camera which can be useful to create cutscenes  

## Quick start

1. Back up your work and close Scrap Mechanic, both editors, Mod Tool and MMT.
2. Run MMT-Menu-Setup.exe. Windows may ask for administrator approval. Alternatively, extract the complete Windows ZIP and run Install MMT Menu.cmd.
3. Open MMT Menu, expand Parameters, choose features and click Apply settings. Launch Mod Tool as usual.
4. To temporarily disable changes, switch MMT off and click Apply settings.

## Uninstall

Close the game, editors and MMT. Choose MMT Menu in Windows Settings under Apps, or run Uninstall MMT Menu.cmd from the **installed** folder. Confirm the prompt. The uninstaller restores the supported original editor files before removing matching MMT files. It keeps settings, backups, user edits and Custom Game projects. In a development checkout it preserves the source tree.

If restoration fails after a game update, keep the backups and report the game build and error. Avoid applying patches for a different version.

## Compatibility

This release targets the Windows editors bundled with Scrap Mechanic 1.1.0.917. The installer checks the original files before applying changes. Back up your projects and close the editors and Mod Tool first. Use OFF before updating the game. A game update may require a new MMT build.

See [feature notes](README.txt) and the [cutscene trigger guide](source/cutscene-demo/Trigger-guide.txt).

## Standalone installer

Run MMT-Menu-Setup.exe from the Windows distribution. Close Mod Tool, both editors and any open menu first. The unsigned installer requests administrator access and uses Program Files/SM Tile maker mod. It offers a desktop shortcut. Existing installations at that path are updated in place. If that path is a junction, Windows writes to its target.

A red World height brush label with the tooltip "MMT Dependent!" means the saved elevations require the MMT terrain script or equivalent Custom Game support during gameplay. The menu window can stay closed. Custom dimensions use native bounds, though the desert border can look different without MMT.

## Building the editor extensions

Use Windows x64, Python 3.12, Zig 0.17.1 on PATH, Windows PowerShell 5.1 and the .NET Framework 4 compiler. Start with clean game files. From the repository root run

    python -m pip install -r requirements.txt
    python build.py "C:\Path\To\Scrap Mechanic"

The build copies both original editors into an ignored working directory, compiles the extensions and checks 256 Tile Maker configurations and 8 World Builder configurations. It also builds MMT Menu.exe. Compiler metadata can change the binary hashes between builds. Keep each generated manifest with its matching binary.

Run the optional offline checks after building with the following command. The script runs both simulated camera suites, checks Windows PowerShell syntax, compiles the tile scanners and runs the launcher self-check.

    powershell.exe -NoProfile -File .\CheckBuild.ps1 "C:\Path\To\Scrap Mechanic"

## Additional resources

Setup uses your local Scrap Mechanic 1.1.0.917 installation. It verifies the game database schema, creates an empty playtest save, builds the 30-item icon atlas from stock game icons, and generates a blank tile for Scan. No personal save or external asset pack is needed. A different schema stops installation to prevent an incompatible save.

## Building Setup

After building the menu, run the following command from the repository root.

    python BuildSetup.py --public

The dist/public folder will contain the ZIP and MMT Menu Setup.exe. The installer embeds the ZIP and verifies its checksum before installation. Run the installer with --check to verify extraction without applying changes.

## Installation and upgrades

Turn MMT off in the previous installation before installing a different build, including one compiled locally. Keep backups. Use the uninstaller to remove MMT. The changes you explicitly install in Custom Game projects remain in those projects.

Run Install MMT Menu.cmd after building. Open the installed MMT Menu.exe and select features under Parameters. The installer requests administrator access to update the editors. Test on copies of your projects.

## Contributing

Open an issue with the editor version and reproduction steps, or send a pull request. Please keep game binaries, saves, generated assets, private paths and account identifiers out of contributions. Run the build checks before submitting changes.

## AI Disclosure
the MMT menu has ai assisted code

## License

The MIT license covers original MMT code. Scrap Mechanic and its assets belong to their respective owners. This project is independent of Axolot Games.
