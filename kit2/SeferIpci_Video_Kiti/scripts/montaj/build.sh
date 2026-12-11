set -e
K="$(cd "$(dirname "$0")/../.." && pwd)"; O=$K/cikti; S=$K/girdiler/ses; A=$K/cikti/anim; mkdir -p "$S" "$A" "$O"
ENC="-c:v libx264 -preset medium -crf 18 -r 30 -pix_fmt yuv420p -c:a aac -b:a 192k -ar 48000 -ac 2"
dur(){ ffprobe -v error -show_entries format=duration -of csv=p=0 "$1"; }
silent(){ # out in
  ffmpeg -v error -y -i "$2" -f lavfi -i anullsrc=r=48000:cl=stereo -map 0:v -map 1:a -shortest $ENC -t $(dur "$2") seg/tmp_$1.mp4 && mv seg/tmp_$1.mp4 seg/$1.mp4; }
voiced(){ # out anim wav
  L=$(dur "$2"); V=$(dur "$3"); T=$(python3 -c "print(max($V+0.9,$L))")
  ffmpeg -v error -y -i "$2" -i "$3" -filter_complex "[0:v]tpad=stop_mode=clone:stop_duration=60,trim=duration=$T,setpts=PTS-STARTPTS[v];[1:a]adelay=300|300,apad,atrim=duration=$T[a]" -map "[v]" -map "[a]" $ENC seg/tmp_$1.mp4 && mv seg/tmp_$1.mp4 seg/$1.mp4; }
silent s01 $O/GH_00_Kanca.mp4 &
silent s02 $O/GH_01_Acilis.mp4 &
wait
silent s04 $O/GH_02_Besiktas_Sag_Kanatlari.mp4 &
silent s06 $O/GH_04_Sezon_Karsilastirma.mp4 &
wait
silent s07 $O/GH_04b_Cerny_Karsilastirma.mp4 &
voiced s08 $A/05.mp4 $S/profil.wav &
wait
voiced s09 $A/05b.mp4 $S/harita.wav &
voiced s10 $A/06.mp4 $S/savunma.wav &
wait
voiced s11 $A/07.mp4 $S/zayif.wav &
voiced s12 $A/07b.mp4 $S/mackarti.wav &
wait
# 07c kesitler with p1..p6 at offsets
ffmpeg -v error -y -i $A/07c.mp4 -i $S/p1.wav -i $S/p2.wav -i $S/p3.wav -i $S/p4.wav -i $S/p5.wav -i $S/p6.wav -filter_complex "[1:a]adelay=300|300[a1];[2:a]adelay=26500|26500[a2];[3:a]adelay=33600|33600[a3];[4:a]adelay=47600|47600[a4];[5:a]adelay=56800|56800[a5];[6:a]adelay=67700|67700[a6];[a1][a2][a3][a4][a5][a6]amix=inputs=6:normalize=0,apad,atrim=duration=86.4[a]" -map 0:v -map "[a]" $ENC -t 86.4 seg/tmp_s13.mp4 && mv seg/tmp_s13.mp4 seg/s13.mp4 &
voiced s14 $A/08.mp4 $S/m11.wav &
wait
silent s15 $O/GH_09a_Bonservis_Karti.mp4 &
voiced s16 $A/09.mp4 $S/sonsoz.wav &
wait
voiced s17 $A/10.mp4 $S/siradaki.wav
printf "file 'seg/%s.mp4'\n" s01 s02 s03 s04 s05 s06 s07 s08 s09 s10 s11 s12 s13 s14 s15 s16 s17 s20 > list.txt
ffmpeg -v error -y -f concat -safe 0 -i list.txt -c copy -movflags +faststart $O/tmp_final.mp4 && mv $O/tmp_final.mp4 $O/GH_Final_Sesli.mp4
echo DONE
