# MMT Menu

MMT Menu is an unofficial Windows mod for the Scrap Mechanic Tile Maker and World Builder. It adds terrain tools, custom sizes, animation previews, playtesting and tools for Custom Game authors.

## Compatibility

This beta targets the Windows editors bundled with Scrap Mechanic 1.1.0.917. The installer checks the original files before applying changes. Back up your projects and close the editors and Mod Tool first. Use OFF before updating the game. A game update may require a new MMT build.

See [feature notes](README.txt) and the [cutscene trigger guide](source/cutscene-demo/Trigger-guide.txt).

## Building the editor extensions

Use Windows x64, Python 3.12, Zig 0.17.1 on PATH, Windows PowerShell 5.1 and the .NET Framework 4 compiler. Start with clean game files. From the repository root run

    python -m pip install capstone pefile keystone-engine
    python build.py "C:\Path\To\Scrap Mechanic"

The build copies both original editors into an ignored working directory, compiles the extensions and checks 256 Tile Maker configurations and 8 World Builder configurations. It also builds MMT Menu.exe. Compiler metadata can change the binary hashes between builds. Keep each generated manifest with its matching binary.

## Additional resources

This source tree omits the game, derived artwork, template save and blank tile. For full playtest and conversion support, supply the following local files from a matching MMT runtime package before installing. Leave those features off if they are missing.

- asset-converter/Blank.tile
- playtest/EmptyPlaytest.db
- playtest/RenderedIcons/IconMap.xml and IconMap.png

Run Install MMT Menu.cmd after building. Open the installed MMT Menu.exe and select features under Parameters. The installer requests administrator access to update the editors. Test on copies of your projects.

## License

The MIT license covers original MMT code. Scrap Mechanic and its assets belong to their respective owners. This project is independent of Axolot Games.
