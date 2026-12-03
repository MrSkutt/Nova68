# AlbCompare

Jämför Nova 68:s ljudchip med synthen i AMOS Like Basic (ChiptuneSynth) sampel för sampel.
Varje fall är ett trackerinstrument som spelar en ton och släpps. ALB renderar det med
`RenderSong`, och Nova-chipet får samma instrument översatt till registren. Utskriften
visar största skillnaden, och den ska vara 0.

Kräver att `AmosLikeBasic` ligger bredvid `Nova 68`. Projektet ingår inte i lösningen.

```sh
cd tools/AlbCompare && dotnet run -c Release
```
