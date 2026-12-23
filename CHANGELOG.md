## v0.1.16

- Fixed: characters with two-part names (like Dr Flamel) are now handled in the update check, so you are never mistaken for someone else, and the issue report's Discord text shows your whole name.
- Fixed: party and raid members with two-part names are now recognized, so their minimap tooltip is not mistaken for a gathering node.

## v0.1.15

- Updated: herb and ore spawn points refreshed from the latest ForeverDB data (December 19); adds the ooze covered veins (Silver, Gold, Truesilver, Thorium and Rich Thorium).

## v0.1.14

- Updated: herb and ore spawn points refreshed from the latest ForeverDB data (December 17): about 2,700 more Classic spawn points and many more points that players saw in WoW Forever, and two more zones.

## v0.1.13

- New: Update check: each addon now tells you in chat, once, when a newer version is out. Players running it share their version with guildmates and group members, and anyone with an older copy is told. Nothing is sent to any website.

## v0.1.12

- New: one welcome window and one What's new window for all of the add-ons (type /myaddons or /whatsnew to open them again), and a one-window health overview in the issue log
- New: every window now wears your faction's look out of the box (red for Horde, blue for Alliance, with the faction crest) with the plain X close button, and window looks are synced between windows by default
- New: much more artwork to pick from under Options and looks > Artwork: crests, dividers, banners and edge borders in fret, cloud, Celtic, scroll, flourish, geometric and circuit-board styles
- New: Options and looks sliders for extra window width and height (windows are a little roomier by default), and for how far the edge ornaments stop short of the corner pieces; they fade out toward their ends
- Fixed: windows no longer show through each other, the divider under the title no longer cuts through the controls below it, long option labels no longer run into the next row, and the docked Options and Look tabs no longer sit on the title banner

## v0.1.11

- Changed: in the zone box on the map, herbs and ores are now coloured by how hard they are to harvest against your own Herbalism or Mining skill (red too hard, orange, yellow, green, grey too easy), with the skill needed after each name. With no profession, they are coloured by how late in the skill range they sit

## v0.1.10

- New: the herbs, ores and leather in the zone box on the world map are colour-coded item by item

## v0.1.9

- Fixed: typing a color code in the color picker's box and pressing Apply gave an error on this client; it now sets the color
- Minimap pins now hide when Find Minerals / Find Herbs shows a real node near them (15 yards, up from 10; change it under Options and looks > Pins). Minimap icon size goes up to 60
- New: Shift+right-click the minimap button to turn just the minimap pins on or off (right-click still toggles all pins)
- New: 24 more corner pieces to choose from under Options and looks > Artwork > Corner pieces: Chinese fret, cloud and wave, Celtic knots, scrollwork, flourishes and geometric styles

## v0.1.8

- New: a button in the corner of the world map: click shows or hides the gathering nodes, right-click shows or hides the zone guide box
- New: option to show or hide the zone guide box at the bottom left of the world map
- Changed: the node list window is roomier, so its text no longer crowds

## v0.1.7

- New: the issue window (/issues) has a "Copy for Discord" button: it puts the issues in a message ready to paste into a Discord DM (add-ons cannot reach Discord themselves). Routine records such as a throttled auction house or a sound that played are filed under Notes, not counted as issues

## v0.1.6

- Changed: the Look options window is roomier, so the controls no longer crowd each other

## v0.1.5

- New: crests for the window watermark. Pick one from the watermark/emblem list in the Look options: the Horde and Alliance crests, the Alliance lion, Kirin Tor, a Horde symbol, and a crest for every race (Human, Dwarf, Night Elf, Gnome, Draenei, Worgen, Orc, Troll, Tauren, Forsaken, Blood Elf, Goblin, Pandaren). The race and faction crests always show in their own colors

## v0.1.4

- Now published on CurseForge as well as Wago and GitHub. No changes to the add-on itself

## v0.1.3

- Publishing fix: the Wago upload now finds its key, so this version reaches Wago. No changes to the add-on itself

## v0.1.2

- Updated the built-in herb and ore spawn points to the latest ForeverDB.net data (build of 2026-11-27)
- The Nodes list now counts the built-in spawn points too, so it is no longer empty before you have learned any nodes; the heading shows learned nodes and built-in points separately
- Forager is now released from GitHub and published on Wago
- Forager still carries all of its data itself and does not read or need any other add-on

## v0.1.1

- A spawn point is no longer drawn on top of a node that is really there: when Find Minerals or Find Herbs shows a node on a spawn point, Forager hides its own icon on the minimap and on the world map until that node is gone
- Removed the "Data from ForeverDB.net" line from the spawn point tooltip. The credit stays in the README and NOTICE.txt

## v0.1.0

- First version: learns ore and herb nodes from gathering and from the game's minimap dots, shows them on the world map and minimap, suggests the next node, and logs gathering sessions.
