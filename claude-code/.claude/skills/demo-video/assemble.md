# Review and assembly

The local ffmpeg has no `drawtext`, so text is rendered in Chrome and screenshotted.

## Contact sheet (review a raw take)

```sh
D=~/notes/PC-123/demo; S=<scratchpad>/sheet; mkdir -p $S
dur=$(ffprobe -v error -show_entries format=duration -of csv=p=0 $D/raw-after.mp4)
i=0; for t in $(seq 1 2.5 $dur); do
  ffmpeg -hide_banner -loglevel error -y -ss $t -i $D/raw-after.mp4 -frames:v 1 -vf scale=640:-1 $S/$(printf %03d $i).png
  i=$((i+1)); done
ffmpeg -hide_banner -loglevel error -y -pattern_type glob -i "$S/*.png" -vf tile=3x6 -frames:v 1 $S/sheet.jpg
```

Read `sheet.jpg`. Frames run left to right, top to bottom, 2.5 s apart.

## Title cards

Copy `title.html` from this skill folder into the demo folder. In the DevTools Chrome (viewport still
1920x1080), open `file://<demo>/title.html?N#<url-encoded text>` (change `?N` each time so the page
reloads), `await document.fonts.ready`, `take_screenshot` with no `filePath`, then copy the PNG from the
reported path to `card-title.png`, `card-before.png`, `card-after.png`. Keep titles to about five words.

## Join

zsh reads `$var[x]` as an array subscript, so always write `${var}` inside filter strings.

```sh
cd ~/notes/PC-123/demo
T=2.5; C=2.0; B=30; A=37; F=0.5   # title, card, before clip, after clip, fade (seconds)
norm="scale=1920:942,setsar=1,fps=30,format=yuv420p"
o1=$(echo "$T - $F" | bc); o2=$(echo "$o1 + $C - $F" | bc)
o3=$(echo "$o2 + $B - $F" | bc); o4=$(echo "$o3 + $C - $F" | bc)
ffmpeg -hide_banner -loglevel error -y \
  -loop 1 -framerate 30 -t $T -i card-title.png \
  -loop 1 -framerate 30 -t $C -i card-before.png \
  -t $B -i raw-before.mp4 \
  -loop 1 -framerate 30 -t $C -i card-after.png \
  -t $A -i raw-after.mp4 \
  -filter_complex "[0:v]${norm}[v0];[1:v]${norm}[v1];[2:v]${norm},trim=duration=${B},setpts=PTS-STARTPTS[v2];[3:v]${norm}[v3];[4:v]${norm},trim=duration=${A},setpts=PTS-STARTPTS[v4];[v0][v1]xfade=transition=fade:duration=${F}:offset=${o1}[x1];[x1][v2]xfade=transition=fade:duration=${F}:offset=${o2}[x2];[x2][v3]xfade=transition=fade:duration=${F}:offset=${o3}[x3];[x3][v4]xfade=transition=fade:duration=${F}:offset=${o4}[out]" \
  -map "[out]" -c:v libx264 -preset slow -crf 20 -pix_fmt yuv420p -movflags +faststart PC-123-slug-before-after.mp4
```

Set `B` and `A` to end each clip a second or two after its last beat; the screencast keeps recording
while Claude stops it, so raw takes have an idle tail. Run the contact sheet on the final file too.

A single clip without cards: `ffmpeg -i raw.mp4 -t <end> -vf "scale=1920:-2,fps=30" -c:v libx264
-preset slow -crf 20 -pix_fmt yuv420p -movflags +faststart out.mp4`.
