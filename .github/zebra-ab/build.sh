#!/usr/bin/bash
# Fork-only A/B of Zebra 0.9.0 against 0.9.1 on json-serde (one runner, both releases).
# Builds A (0.9.0 emit + its bundled zig), B (0.9.1 + its zig), the two zig crosses, and
# the two runtime swaps (A's app.zig with B's zebra_rt.zig and vice versa), checks each
# against the suite's expected outputs, then times them interleaved with ab.py.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
W=$HOME/ab
mkdir -p "$W/bin"

install() { # tag dist sha dir
  curl --fail --location --retry 3 -o "$W/$4.tar.gz" \
    "https://github.com/torial/zebra-language/releases/download/$1/$2.tar.gz"
  echo "$3  $W/$4.tar.gz" | sha256sum -c -
  mkdir -p "$W/$4"
  tar -xzf "$W/$4.tar.gz" -C "$W/$4"
}
install v0.9.0_zig0.17 zebra-0.9.0_zig0.17-linux-x86_64 \
  221de2f20470ca451d6765c33f6ce211c0d1ad201ec926a4c50fddd4a6a231af A
install v0.9.1_zig0.17 zebra-0.9.1_zig0.17-linux-x86_64 \
  f7fac30be60b5a82f85e44ae9ad7ae6b0492298abf02bc811d15a7e24b996b38 B
ZA=$W/A/zebra-0.9.0_zig0.17-linux-x86_64
ZB=$W/B/zebra-0.9.1_zig0.17-linux-x86_64
for z in "$ZA" "$ZB"; do
  echo "== $z: $("$z/zebra" --version)   zig $("$z/zig/zig" version)"
  sha256sum "$z/zig/zig"
  (cd "$z/zig/lib" && find . -type f | LC_ALL=C sort | xargs sha256sum | sha256sum)
done

SRC=$ROOT/bench/algorithm/json-serde
for v in A B; do
  mkdir -p "$W/e$v"
  cp "$SRC/1.zbr" "$W/e$v/app.zbr"
  z=$ZA; [ $v = B ] && z=$ZB
  (cd "$W/e$v" && "$z/zebra" --release --emit-zig --output-dir zout app.zbr)
  echo "== $v emitted:"; ls -l "$W/e$v/zout"
done

echo "== diff app.zig (A -> B)"
diff -u "$W/eA/zout/app.zig" "$W/eB/zout/app.zig" || true
echo "== zebra_rt.zig (A -> B): changed lines"
diff -u "$W/eA/zout/zebra_rt.zig" "$W/eB/zout/zebra_rt.zig" > "$W/bin/rt.diff" || true
grep -c '^[-+][^-+]' "$W/bin/rt.diff" || true

build() { # name emitdir zebradir
  "$3/zig/zig" build-exe "$2/app.zig" -OReleaseFast -lc -mcpu=broadwell \
    -femit-bin="$W/bin/$1" --cache-dir "$W/cache-$1"
}
build AA "$W/eA/zout" "$ZA"
build BB "$W/eB/zout" "$ZB"
build AzB "$W/eA/zout" "$ZB"   # A's emit, B's zig
build BzA "$W/eB/zout" "$ZA"   # B's emit, A's zig
SWAPS=""
for s in "appA_rtB eA eB" "appB_rtA eB eA"; do
  set -- $s
  mkdir -p "$W/$1"
  cp "$W/$2/zout/"* "$W/$1/"
  cp "$W/$3/zout/zebra_rt.zig" "$W/$1/zebra_rt.zig"
  if build "$1" "$W/$1" "$ZB" 2> "$W/$1.err"; then SWAPS="$SWAPS $1"
  else echo "== $1 does not compile (runtime interface changed):"; head -20 "$W/$1.err"; fi
done

cd "$SRC"
for b in AA BB AzB BzA $SWAPS; do
  "$W/bin/$b" sample 10 | diff - sample_10_out
  "$W/bin/$b" canada 3 | diff - canada_3_out
  echo "== $b matches sample_10_out and canada_3_out"
done
for b in AA BB; do
  echo "== /usr/bin/time -v $b sample 5000 (cross-check of ab.py's rss):"
  /usr/bin/time -v "$W/bin/$b" sample 5000 2>&1 >/dev/null | grep -E 'Maximum resident|Elapsed'
done

N=${AB_N:-31}
ARGS=("AA=$W/bin/AA" "BB=$W/bin/BB" "AzB=$W/bin/AzB" "BzA=$W/bin/BzA")
for s in $SWAPS; do ARGS+=("$s=$W/bin/$s"); done
ARGS+=("ctl+10%=$W/bin/AA@sample 5500|canada 17")
python3 "$HERE/ab.py" "$N" "$SRC" "${ARGS[@]}"
