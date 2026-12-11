#!/bin/bash
# Yatay (1920x1080) bir kesiti Instagram Reels / dikey formata çevirir.
# Kullanım: ./reels_dikey.sh kesit.mp4 altyazi.ass cikis.mp4
# Katman: assets/maskeler/reels_ust_alt_katman.png (üst başlık + "Tam analiz YouTube'da" butonu + NexDrive logo)
IN=$1; ASS=$2; OUT=$3; R="$(cd "$(dirname "$0")/../.." && pwd)"; K=$R/assets/maskeler/reels_ust_alt_katman.png; M=$R/assets/Fon_Muzigi.m4a
T=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$IN")
ffmpeg -y -i "$IN" -i "$K" -i "$M" -filter_complex "\
[0:v]split[a][b];[a]scale=-2:1920,crop=1080:1920,boxblur=30:3,eq=brightness=-0.12[bg];\
[b]scale=1080:608[in];[bg][in]overlay=0:656[v1];[v1][1:v]overlay=0:0,subtitles=$ASS:fontsdir=$R/assets/fonts[v];\
[0:a]asplit[v1a][v2a];[2:a]atrim=duration=$T,asetpts=PTS-STARTPTS,volume=-11dB,afade=t=in:d=1[mu];\
[mu][v2a]sidechaincompress=threshold=0.03:ratio=4:attack=50:release=600[md];[v1a][md]amix=inputs=2:normalize=0,alimiter=limit=0.97[a]" \
-map "[v]" -map "[a]" -c:v libx264 -preset medium -crf 19 -r 30 -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart "$OUT"
