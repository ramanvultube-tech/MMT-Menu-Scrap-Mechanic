MMT Menu - Tile Maker revision 47 / World Builder revision 13
Supported game/editor build: Scrap Mechanic 1.1.0.917.
The former VT tab and VT .tile load fix have been removed. The updated game's
native voxel tab and loading code are preserved.

Install: extract the entire ZIP, close both editors and the Mod Tool, and run
Install MMT Menu.cmd. Open MMT Menu.exe, expand Parameters, choose features,
and Apply settings. Keep the app, playtest and asset-converter folders beside
MMT Menu.exe. No Python or development tools are required.

The main OFF switch restores supported original editor files. Reconnect checks
both editors and their helper files and repairs the selected configuration.
Backups and user settings are retained. Unsupported editor builds are refused.
Settings: %LOCALAPPDATA%\SMTileMakerMod\settings.json

Tile Maker features
- All VT material sets: also lists Onboarding, Mininghub, Scrapyard and
  Controlstation. Preserves native material IDs and gameplay definitions.
- Terrain edge mover: hold Alt with the height brush to edit the boundary.
- Animation preview: Play/Stop, Reset and an inline speed multiplier for selected
  kinematics; playback continues after deselection. Track storage grows to match
  the key count, including the 256-key ending ship. Unsupported curve data or
  memory failures show a message. This previews authored tracks;
  it does not simulate campaign physics or kinematic Lua sound/effect events.
- Custom tile size: rectangular 1-128 cell dimensions, ground on/off and indoor
  or outdoor preview. One cell is 64 game units. Sky is a preview/world setting;
  a .tile file does not independently store a Custom Game environment.
- Level brush: brush terrain toward an entered signed height with normal falloff.
- Favourites fix: commit native favourites after additions/removals.
- Fast load: cache missing-resource checks between editor launches.
- Tile playtest: save and click Test beside the filename.

World Builder features
Red labels mark features that require MMT runtime support in normal gameplay.
Hover for "MMT Dependent!". The menu window can stay closed.
The world height brush writes extra elevation samples. Without the MMT terrain
script or equivalent support in a Custom Game, these heights are ignored.
Custom world dimensions use native bounds. The desert fade can differ without MMT.
- Custom world size: rectangular 1-128 cells, with native bounds.
- Height brush: a circular terrain-following brush; Ctrl lowers, Shift smooths.
  Size selects radii from 8 to 128 units. Heights are saved in the .world;
  source tiles are untouched. FLAT/FLATTEN regions and contents move vertically.
- World playtest: save and click Test beside the file controls. Uses the saved
  layout, rotations and heights, spawning above the center of the world bounds.

Playtests use a disposable save and restricted unlimited Creative inventory,
including the creative lift. Only required content definitions are staged.
Steam may ask for confirmation. Leaving to Menu closes the playtest process.
Stock, Survival and Custom Game grass/clutter definitions are registered in Tile
and World tests. Custom clutter meshes/textures are staged with source paths.
Start a fresh Test after updates to regenerate its content catalogs.
Tile and World tests share a publication lock. An overlapping Test request is
rejected while the generated Custom Game is being prepared or used. Before
launch, every staged dependency and the complete backpack kit are checked.

Automatic elevator travel
The elevator panel offers Travel. Related tiles are discovered in the owning
Custom Game and, as a fallback, stock content. Discovery follows nested prefabs
and connected onward stops. It uses authored elevator areas/connection tags and
custom volume tags ending in _PORTAL or _TELEPORT. One matching destination is
selected automatically; multiple matches show an in-game destination list.
Untagged transport areas share that list rather than requiring a manual route file.

Only the chosen destination world is created. Its entrance cells are loaded
before native portal transfer. Return to departure restores the actual source
world and entrance, including a placed World Builder tile. Remain inside the
transport volume. Missing areas or failed streaming cancel instead of moving
the player to an unloaded location. This does not recreate a Custom Game's
quests, procedural floor generation, or arbitrary scripted teleport rules.
Main elevator panels and depth displays use playtest-only server adapters while
retaining their native client button poses, hit areas, sprites and effects.

Portable paths
Steam libraries and app manifests locate Scrap Mechanic. Native Test actions
locate their own editor folder and the Windows system directory at runtime.
Managed launchers beside the editors point to the current menu installation.
Tile Test forwards the active ground material, voxel material and sky selection,
including explicit zero values, rather than reverting to the tile defaults.
After moving the menu or game, open MMT Menu and press Reconnect to refresh them.
No fixed user name, game drive, menu drive or Windows drive is required.

Validation
All 256 supported Tile Maker and 8 World Builder patch combinations, native
Tile/World launcher callbacks,
Unicode/relocated paths, ASLR, reconnect/restore, terrain and Lua travel checks
pass. Real tile and world content staging has been checked. The updated elevator
transfers and destination picker still need an in-game visual/playthrough check.

2026-12-09 playtest stability and console updates
Moving rail kinematics keep their complete source definitions, including their
navigation surfaces, collision, physics and scripts. Tile playtests now use the
game's kinematic storage restoration, world coordinates and terrain task tick,
and consume prepared prefab content once, as the normal terrain loaders do.
These loading corrections pass offline comparisons with the installed loader.
The track-cart fix has been confirmed working by the user. Start a fresh Test
after updates to rebuild the generated catalog.
Test launches its helper with CREATE_NO_WINDOW and no inherited console, keeping
Tile Maker/World Builder debug windows separate from the PowerShell helper.

Scriptable nodes in playtests
Tile and World tests initialize the stock NodeScriptableManager and create the
runtime objects for authored SCRIPTABLE_NODE nodes, including kinematic area
triggers. Referenced scriptable definitions and Custom Game script resources
are selected from tile/prefab contents. Trigger entry, exit, single-use and
player/bot filtering use the game's own scripts. Custom quest logic still needs
its owning campaign managers. Start a fresh Test after updating the menu.

Asset conversion materials
UV1 detail-normal materials can use a native kinematic shader without the extra
detail layer when no exact shader exists. Base texture/UV assignments, paint,
normal maps and geometry are preserved. Fine surface detail and asset-only
grunge/metal effects can differ. Scan again to regenerate converted definitions.
Each conversion also has native parent and _parented child variants. Give a
parent a unique name and choose it in a child's parentedKinematic/rootName.
Set parentName when the child belongs under another child in that hierarchy.
Both belong to the same tile/storage group. Existing conversion UUIDs stay
valid; rescanning also upgrades retained conversions in the generated catalog.
Source asset thumbnails are copied into the editor's harvestable icon category
for both converted UUIDs. Custom Game thumbnails take priority. Rescanning also
repairs retained conversions' icons. If the source has no thumbnail, Scan reports
it and leaves that conversion's default icon. Reopen Tile Maker to reload icons.

Parented animation preview
Playing a parent also moves its linked children and nested children, even when
they are unselected. Uses name, parentedKinematic/rootName and optional parentName
from native kinematics, including converted variants. Selected children's own
tracks can play together with the parent. Pause and Reset update the hierarchy;
authored placements remain untouched. Missing, duplicate or cyclic links are
skipped with a diagnostic. The hierarchy uses a 16 MiB memory budget.
For native children, preview buttons also appear with Parented Kinematic Param,
so saved animation remains accessible when the Track subtree is hidden. Controls
use the child's existing keys; they do not replace the authored track. Converted
children use the native inspector order, with parenting before Track.
Animation Preview also exposes the native Parent Name selector. Root Name is
always the top-level parent's name; Parent Name selects an intermediate child.
For A -> B -> C, both B and C use Root Name A, and C uses Parent Name B. The
original template is restored when Animation Preview is disabled; Reconnect
repairs it after game verification.
Play restarts a finished non-looping preview. An unchanged invalid hierarchy
warns once, so it does not interrupt every Play/Pause/Reset click. Preview actions,
stops and link status are written to %LOCALAPPDATA%/SMTileMakerMod/AnimationPreview.log
for diagnostics; frames are not logged continuously and the file is size-limited.

Cinematic editor
Choose Install under Parameters and select a Custom Game folder.
Choose Yes for nodes and playback or No for nodes only. Reload the project.
The Custom Game can play shots without MMT when playback is installed.
Editor preview and extra key FOV controls require Animation Preview.
With Animation Preview on, select a single Cutscene Key to open Camera.
Each camera runs independently. Track keys play in list order.
Perspective vertical FOV is in degrees (10-170, default 60). Play / Stop starts or freezes
the shot. Reset returns to the first key. Reselect to see a single key.
Keep one key selected. The demo supports one path of up to 64 keys.
Preview uses the selected node. /shot chooses the nearest camera in the nearby 3x3 cells.

Expand Track on a Cutscene Key and add keys to the nested track array.
Use position and rotation relative to the camera node, duration to the next
key and Override FOV to reveal FOV.
Easing on each starting key controls position, rotation and FOV to the next key.
Animation Preview exposes these FOV fields in the shared Track inspector. Empty tracks use the original node pose.
The demo uses smooth interpolation. Advanced kinematic options are ignored.

Cutscene Key transitions
startAtNode blends from the main editor view or player camera to the selected
or nearest camera node. An identical first key adds no extra wait.
endAtNode blends back to the player in game or the initial viewport in preview. Each transition uses seconds and nodeEasing
(default easeInOutSine). Both switches default off. Reset shows the first pose.
Include the demo node definitions and Lua player in the Custom Game.
