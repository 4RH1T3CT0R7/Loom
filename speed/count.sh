set -u
S=$1; O=$PWD/out; mkdir -p $O; HERE=$PWD
export SWIFT_DETERMINISTIC_HASHING=1 LP_NUM_THREADS=1
[ -d bin/head ] || cp -r bin/base bin/head
say() { echo "SPEED| $*"; }
if [ $TARGET = desktop ]; then
  shoot() {
    local a=() i; for ((i = 0; i < $2 + 29; i++)); do a+=(--wait 0); done
    (cd bin/$1 && timeout 300 ./LoomDesktop --bench $S --frames $FRAMES --json /dev/null --scale 1 --shot $3 "${a[@]}") >> $O/pictures.log 2>&1
  }
  same=0; bad=""; colours=999999999
  for k in $((FRAMES / 4 - 1)) $((FRAMES / 2 - 1)) $((FRAMES * 3 / 4 - 1)) $((FRAMES - 1)); do
    for try in 1 2 3 4; do
      shoot base $k $O/base-$k.png; shoot head $k $O/head-$k.png
      if [ -s $O/base-$k.png ] && cmp -s $O/base-$k.png $O/head-$k.png; then ok=1; break; else ok=0; fi
    done
    if [ $ok = 1 ]; then same=$((same + 1)); c=$(identify -format %k $O/base-$k.png); [ $c -lt $colours ] && colours=$c; rm $O/head-$k.png; [ $try = 1 ] || echo "frame $k equal at try $try"
    else bad="$bad frame $k: $(compare -metric AE $O/base-$k.png $O/head-$k.png null: 2>&1 | head -c 60) pixels;"; fi
  done
  [ -z "$bad" ] && echo "pictures identical ($same frames, at least $colours colours)" > $O/same.txt || echo "PICTURES DIFFER:$bad" > $O/same.txt
  tail -3 $O/pictures.log; part=3
  for mark in '$s11LoomDesktop5UsageVACycfC' '$s15LoomBenchScenes13ProcessMemoryO13peakMegabytesSdvgZ' none; do nm bin/base/LoomDesktop | grep -qF " $mark" && nm bin/head/LoomDesktop | grep -qF " $mark" && break; done
  [ $mark != none ] || { say "$S: no function marks the measured frames any more, see Bench.swift (Usage)"; exit 1; }
else
  for s in base head; do (cd bin/$s && ./speedbench check $S $FRAMES) > $O/check-$s.txt 2> $O/check-$s.err || { say "$S: the bench failed on $s"; tail -5 $O/check-$s.err; exit 1; }; done
  cmp -s $O/check-base.txt $O/check-head.txt && echo "results identical ($(wc -l < $O/check-base.txt) lines)" > $O/same.txt || { echo "RESULTS DIFFER: $(diff $O/check-base.txt $O/check-head.txt | grep -c '^<') lines" > $O/same.txt; diff $O/check-base.txt $O/check-head.txt | head -20; }
  mark=speed_mark; part=2
fi
echo "counting between calls of $mark"
count() {
  local d=$O/$1$2 pid f x t0=$SECONDS; mkdir -p $d; cd $HERE/bin/$1
  if [ $TARGET = desktop ]; then
    Xvfb :$3 -screen 0 1920x1440x24 -nolisten tcp > /dev/null 2>&1 & x=$!; sleep 3
    set -- ./LoomDesktop --bench $S --frames $FRAMES --json /dev/null
  else x=; set -- ./speedbench run $S $FRAMES; fi
  DISPLAY=:${3:-0} valgrind --tool=callgrind --separate-threads=$THREADS --callgrind-out-file=$d/cg "--dump-before=$mark" "$@" > $d/log 2>&1 & pid=$!
  while kill -0 $pid 2> /dev/null; do
    f=$(compgen -G "$d/cg.$part*" | head -1)
    if [ -n "$f" ] && { grep -q '^totals:' "$f" || [ $(($(date +%s) - $(stat -c %Y "$f"))) -gt 20 ]; }; then kill -9 $pid; break; fi
    [ $((SECONDS - t0)) -lt 4200 ] || { kill -9 $pid; echo "stopped after 70 minutes"; }
    sleep 2
  done
  [ -z "$x" ] || kill $x; echo "$d done after $((SECONDS - t0)) s"
}
for n in $(seq $RUNS); do count base $n $((10 + n)) & count head $n $((50 + n)) & [ $((n % 2)) = 1 ] || wait; done; wait
python3 speed/report.py $O $S $part bin/base/swift-demangle || { for l in $O/*/log; do echo "== $l"; tail -15 $l; done; exit 1; }
rm -f $O/*/cg.1* $O/*/cg.*-0[2-9]* $O/*/cg.*-[1-9]*; [ $part = 2 ] || rm -f $O/*/cg.2*
