set -e
K="$(cd "$(dirname "$0")/../.." && pwd)"; S=$K/girdiler/ses; A=$K/cikti/anim; O=$K/cikti; mkdir -p "$S" "$A" "$O"
ENC="-c:v libx264 -preset medium -crf 18 -r 30 -pix_fmt yuv420p -c:a aac -b:a 192k -ar 48000 -ac 2"
dur(){ ffprobe -v error -show_entries format=duration -of csv=p=0 "$1"; }
voiced(){
  L=$(dur "$2"); V=$(dur "$3"); read T C P <<< $(python3 -c "L=$L;T=max($V+0.9,L);print(T,L-1.2,max(T-L,0.01))")
  ffmpeg -v error -y -i "$2" -i "$3" -filter_complex "[0:v]split[x][y];[x]trim=0:$C,setpts=PTS-STARTPTS,tpad=stop_mode=clone:stop_duration=$P[a1];[y]trim=start=$C,setpts=PTS-STARTPTS[b1];[a1][b1]concat=n=2:v=1:a=0,trim=duration=$T[v];[1:a]adelay=300|300,apad,atrim=duration=$T[a]" -map "[v]" -map "[a]" $ENC seg/tmp_$1.mp4 && mv seg/tmp_$1.mp4 seg/$1.mp4; }
voiced s01 $A/00.mp4 $S/kanca.wav & voiced s04 $A/02.mp4 $S/bjk.wav & wait
voiced s06 $A/04.mp4 $S/sezon.wav & voiced s07 $A/04b.mp4 $S/cerny.wav & wait
voiced s15 $A/09a.mp4 $S/bonservis.wav
ffmpeg -v error -y -f concat -safe 0 -i list.txt -c copy nomusic.mp4
