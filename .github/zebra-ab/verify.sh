#!/usr/bin/bash
# Fork-only, after the sweep (run 50525223998) put json-serde's time step at b5efe7a
# (Json.parse pre-scans the text for the 256-level limit) and its memory step at c51ec43:
#   BF   = 0.9.1 with the depth check moved into the parser (patch_depth.py): if the pre-scan
#          is the cause, BF times like 0.9.0 plus c51ec43's share;
#   R49a = 0.9.0's app.zig + the runtime 0.9.0's compiler emits from 0.9.1's preamble (the
#          sweep's last point), R49b = the same runtime with 0.9.1's app.zig: what separates
#          the sweep's r49 from the real 0.9.1 build.
# depth.zbr checks the limit itself: 256 levels accepted, 257 refused, for arrays and objects,
# on 0.9.1 and on BF; 0.9.0 has no limit, so it must accept 257 (the probe can see a missing guard).
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
W=$HOME/ab
mkdir -p "$W/bin"
SRC=$ROOT/bench/algorithm/json-serde
install() { # tag dist sha dir
  curl --fail --location --retry 3 -o "$W/$4.tar.gz" \
    "https://github.com/torial/zebra-language/releases/download/$1/$2.tar.gz"
  echo "$3  $W/$4.tar.gz" | sha256sum -c -
  mkdir -p "$W/$4"; tar -xzf "$W/$4.tar.gz" -C "$W/$4"
}
install v0.9.0_zig0.17 zebra-0.9.0_zig0.17-linux-x86_64 \
  221de2f20470ca451d6765c33f6ce211c0d1ad201ec926a4c50fddd4a6a231af A
install v0.9.1_zig0.17 zebra-0.9.1_zig0.17-linux-x86_64 \
  f7fac30be60b5a82f85e44ae9ad7ae6b0492298abf02bc811d15a7e24b996b38 B
ZA=$W/A/zebra-0.9.0_zig0.17-linux-x86_64
ZB=$W/B/zebra-0.9.1_zig0.17-linux-x86_64
cp -r "$ZB" "$W/F"; python3 "$HERE/patch_depth.py" "$W/F/stdlib_preamble.zig"
diff "$ZB/stdlib_preamble.zig" "$W/F/stdlib_preamble.zig" || true
cp -r "$ZA" "$W/R"; cp "$ZB/stdlib_preamble.zig" "$W/R/stdlib_preamble.zig"

emit() { # zebradir outdir source
  mkdir -p "$2"; cp "$3" "$2/app.zbr"
  (cd "$2" && "$1/zebra" --release --emit-zig --output-dir zout app.zbr >/dev/null)
}
build() { # name zout-dir zig
  "$3" build-exe "$2/app.zig" -OReleaseFast -lc -mcpu=broadwell -femit-bin="$W/bin/$1" --cache-dir "$W/cache"
}
declare -A ZD=([A]="$ZA" [B]="$ZB" [F]="$W/F" [R]="$W/R")
for v in A B F R; do emit "${ZD[$v]}" "$W/e$v" "$SRC/1.zbr"; done
if cmp -s "$W/eR/zout/zebra_rt.zig" "$W/eB/zout/zebra_rt.zig"; then
  echo "== 0.9.0's compiler + 0.9.1's preamble emits 0.9.1's zebra_rt.zig byte for byte"
else
  echo "== 0.9.0's compiler + 0.9.1's preamble differs from 0.9.1's zebra_rt.zig:"
  diff "$W/eR/zout/zebra_rt.zig" "$W/eB/zout/zebra_rt.zig" | head -40 || true
fi
mkdir -p "$W/R49a" "$W/R49b"
cp "$W/eA/zout/"* "$W/R49a/"; cp "$W/eR/zout/zebra_rt.zig" "$W/R49a/"
cp "$W/eB/zout/"* "$W/R49b/"; cp "$W/eR/zout/zebra_rt.zig" "$W/R49b/"
build AA "$W/eA/zout" "$ZA/zig/zig"
build BB "$W/eB/zout" "$ZB/zig/zig"
build BF "$W/eF/zout" "$ZB/zig/zig"
build R49a "$W/R49a" "$ZB/zig/zig"
build R49b "$W/R49b" "$ZB/zig/zig"
cd "$SRC"
for b in AA BB BF R49a R49b; do
  "$W/bin/$b" sample 10 | diff - sample_10_out
  "$W/bin/$b" canada 3 | diff - canada_3_out
  echo "== $b matches sample_10_out and canada_3_out"
done

echo "== depth probe (256 and 257 levels; arrays and objects)"
BAD=0
for v in A B F; do
  emit "${ZD[$v]}" "$W/d$v" "$HERE/depth.zbr"
  build "depth$v" "$W/d$v/zout" "$ZB/zig/zig"
  for k in arr obj; do
    a=$("$W/bin/depth$v" 256 $k); b=$("$W/bin/depth$v" 257 $k)
    echo "   $v $k: 256 -> $a, 257 -> $b"
    if [ $v = A ]; then [ "$b" = accepted ] || { echo "   CONTROL FAILED: 0.9.0 has no limit"; BAD=1; }
    else [ "$a" = accepted ] && [ "$b" = refused ] || { echo "   FAIL: $v $k"; BAD=1; }; fi
  done
done
[ $BAD = 0 ] || exit 1

python3 "$HERE/ab.py" "${AB_N:-31}" "$SRC" "AA=$W/bin/AA" "BB=$W/bin/BB" "BF=$W/bin/BF" \
  "R49a=$W/bin/R49a" "R49b=$W/bin/R49b" "ctl+10%=$W/bin/AA@sample 5500|canada 17"
