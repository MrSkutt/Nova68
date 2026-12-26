# Little Hours for the Mac

The village of [Nova 68's Little Hours](../../HD/examples/asm/littlehours/littlehours.s), lit by the Mac's graphics card: as a screen saver, on the desktop behind the icons, and in a window. It lives by the same clock and the same year, and its people by the same texts (`village.txt` and the seasons' own files); what is said there is said here.

```
dotnet run -c Release tools/assets/examples/asm/littlehours/make_village.cs fine winter spring-bare spring summer autumn autumn-bare
mac/littlehours/build.sh
mac/littlehours/install.sh
open "$HOME/Applications/Little Hours.app"
```

The first line sees the village by rays, five times as closely as for Nova, and takes some six to ten minutes for each scene. `build.sh` packs what it has seen (some 100 MB a scene; the `.fine` files are not needed after that) and builds both; it needs the command line tools, not Xcode, as the shaders are compiled when they are to be used. `install.sh` puts the screen saver among your own, and the app in the Applications of your home folder.

## The screen saver

Choose Little Hours among the screen savers in System Settings. Under Options: how fast time goes (as it does outside, or a day in two hours, half an hour or ten minutes), which season and what weather it is, whether the day and the hour are shown, whether the camera goes to somebody now and then, and whether it is told what they are doing. Each screen has a camera of its own. On the battery it draws half as many pictures.

## On the desktop

Cmd-D in the app puts the village on the desktop, on every screen: above the wallpaper, below the icons, and the mouse goes through it. The wallpaper is not changed; when the village is taken off, there it is. A small house in the menu bar has what can be chosen: how fast time goes, the season, the weather, the day and the hour, and whether the camera goes to somebody now and then (to begin with it stays where it is). There the village can be opened in a window, too, and be made to open at login. Let the mouse rest on somebody, or on a house, and it is told who that is.

It draws thirty pictures a second, some 1.5 W on an M4 Pro, and none when windows cover all of it; after a while it lets go of its memory, too. It draws less on the battery. When the Mac is to save power, or with Stand Still, there is a new picture three times a minute. macOS chooses black or white for the words of the menu bar by the wallpaper, so there is some light, or shade, behind them when they would be hard to read.

## The app

When the mouse has been still for a while the camera goes to somebody now and then, and tells about them. The mouse points at somebody, or at a house.

| Key | |
|---|---|
| F | time flies, until it is pressed again |
| ← → | time flies back or on, as long as they are held |
| ↑ ↓ | the days go on or back, as long as they are held |
| 1 – 9 | hours of the day |
| S | the next season |
| Space | it is now again |
| W, N | the weather; the northern lights |
| M | the sound, or not (kept) |
| C | the camera by itself, or not |
| Cmd-D | on the desktop, or not |
| Ctrl-Cmd-F | the whole screen |

How it is made:

- `make_village.cs fine` (with `fine.cs`, `closely.cs`) writes what a shader needs of each pixel: its colour on three days of the season, which way it faces, how far away it is, how much of the sky it sees, whether it sees the sun at 32 times of its day, and the four lamps that light it most. The spring and the autumn are seen twice, with leaves and without.
- `shaders.metal` lights that. The water is a mirror with waves, what has leaves sways, and two scenes are mixed in patches while the year goes from the one to the other.
- People are round shapes seen by rays in each frame (`Look.swift`), so they walk smoothly, whichever way they turn.
- The sounds are made as they are heard, nothing recorded (`Sound.swift`): birds by day from spring to autumn and a cuckoo on spring mornings, crickets on summer nights, an owl on autumn and winter nights, rain, the wind, the church striking the hours, and the fireworks at the turn of the year. Only the window is heard, not the desktop or the screen saver. `--sound file.wav --at "2026-05-12 05.40" --seconds 20` writes what is heard to a file.
- A scene's channels are packed one by one (`Pack.swift`), so that only what is needed just now has to be read: two of the sun's 32 times, and the colours of the day.
- `Almanac.swift` has the sun, the moon and the weather as Nova's version has them, `Life.swift` where everybody is, `Year.swift` which scenes a day has, `Director.swift` the camera, and `World.swift` what the screen saver and the desktop have in common. All of that is in `village`, and both `app` and `saver` are built with it.

For pictures and films there is no need of a window: `--shot picture.png --at "2027-06-23 18.41.00" --who station`, and `--film` (see `app/Film.swift`).
