set -e
K="$(cd "$(dirname "$0")/../.." && pwd)"; S=$K/girdiler/ses; A=$K/cikti/anim; O=$K/cikti; mkdir -p "$S" "$A" "$O"
ENC="-c:v libx264 -preset medium -crf 18 -r 30 -pix_fmt yuv420p -c:a aac -b:a 192k -ar 48000 -ac 2"
dur(){ ffprobe -v error -show_entries format=duration -of csv=p=0 "$1"; }
voiced(){
  L=$(dur "$2"); V=$(dur "$3"); read T C P <<< $(python3 -c "L=$L;T=max($V+0.9,L);print(T,L-1.2,T-L)")
  ffmpeg -v error -y -i "$2" -i "$3" -filter_complex "[0:v]split[x][y];[x]trim=0:$C,setpts=PTS-STARTPTS,tpad=stop_mode=clone:stop_duration=$P[a1];[y]trim=start=$C,setpts=PTS-STARTPTS[b1];[a1][b1]concat=n=2:v=1:a=0,trim=duration=$T[v];[1:a]adelay=300|300,apad,atrim=duration=$T[a]" -map "[v]" -map "[a]" $ENC seg/tmp_$1.mp4 && mv seg/tmp_$1.mp4 seg/$1.mp4; }
voiced s08 $A/05.mp4 $S/profil.wav & voiced s10 $A/06.mp4 $S/savunma.wav & wait
voiced s11 $A/07.mp4 $S/zayif.wav & voiced s12 $A/07b.mp4 $S/mackarti.wav & wait
voiced s14 $A/08.mp4 $S/m11.wav & voiced s17 $A/10.mp4 $S/siradaki.wav & wait
ffmpeg -v error -y -f concat -safe 0 -i list.txt -c copy -movflags +faststart $O/tmp_final.mp4 && mv $O/tmp_final.mp4 $O/GH_Final_Sesli.mp4
echo DONE
