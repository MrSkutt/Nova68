# Little Hours for the Mac

The village of [Nova 68's Little Hours](../../HD/examples/asm/littlehours/littlehours.s), lit by the Mac's graphics card. It lives by the same clock and the same year, and its people by the same texts (`village.txt` and the seasons' own files); what is said there is said here.

```
dotnet run -c Release tools/assets/examples/asm/littlehours/make_village.cs fine winter spring-bare spring summer autumn autumn-bare
mac/littlehours/build.sh
open "mac/littlehours/build/Little Hours.app"
```

The first line sees the village by rays, five times as closely as for Nova, and takes some six to ten minutes for each scene (and 150 MB). `build.sh` needs the command line tools, not Xcode: the shaders are compiled when the app starts.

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
| C | the camera by itself, or not |
| Ctrl-Cmd-F | the whole screen |

How it is made:

- `make_village.cs fine` (with `fine.cs`, `closely.cs`) writes what a shader needs of each pixel: its colour on three days of the season, which way it faces, how far away it is, how much of the sky it sees, whether it sees the sun at 32 times of its day, and the four lamps that light it most. The spring and the autumn are seen twice, with leaves and without.
- `shaders.metal` lights that. The water is a mirror with waves, what has leaves sways, and two scenes are mixed in patches while the year goes from the one to the other.
- People are round shapes seen by rays in each frame (`Look.swift`), so they walk smoothly, whichever way they turn.
- `Almanac.swift` has the sun, the moon and the weather as Nova's version has them, `Life.swift` where everybody is, `Year.swift` which scenes a day has, `Director.swift` the camera.

For pictures and films there is no need of a window: `--shot picture.png --at "2027-06-23 18.41.00" --who station`, and `--film` (see `Film.swift`).
