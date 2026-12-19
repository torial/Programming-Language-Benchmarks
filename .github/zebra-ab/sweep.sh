#!/usr/bin/bash
# Fork-only: which 0.9.0..0.9.1 runtime commit slowed json-serde?
# The first A/B (run 50522370996) put the whole slowdown in zebra_rt.zig: 0.9.0's app.zig
# built against 0.9.1's runtime is as slow as 0.9.1, and the two bundled Zigs are the same
# binary. So this keeps 0.9.0's compiler and app.zig fixed and varies only the runtime:
# for every commit that touched selfhost/stdlib_preamble.zig between the tags, the 0.9.0
# compiler emits the runtime from that commit's preamble (it reads the preamble beside its
# binary), and the program is built with it. Controls: the 0.9.0 preamble must give
# 0.9.0's zebra_rt.zig byte for byte, and the 0.9.1 preamble must give 0.9.1's.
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
  mkdir -p "$W/$4"
  tar -xzf "$W/$4.tar.gz" -C "$W/$4"
}
install v0.9.0_zig0.17 zebra-0.9.0_zig0.17-linux-x86_64 \
  221de2f20470ca451d6765c33f6ce211c0d1ad201ec926a4c50fddd4a6a231af A
install v0.9.1_zig0.17 zebra-0.9.1_zig0.17-linux-x86_64 \
  f7fac30be60b5a82f85e44ae9ad7ae6b0492298abf02bc811d15a7e24b996b38 B
ZA=$W/A/zebra-0.9.0_zig0.17-linux-x86_64
ZB=$W/B/zebra-0.9.1_zig0.17-linux-x86_64
echo "== release layout:"; ls "$ZA"
test -f "$ZA/stdlib_preamble.zig"

git clone --quiet --filter=blob:none --no-checkout https://github.com/torial/zebra-language.git "$W/zl"
cd "$W/zl"
mapfile -t COMMITS < <(git rev-list --reverse v0.9.0_zig0.17..v0.9.1_zig0.17 -- selfhost/stdlib_preamble.zig)
COMMITS=("$(git rev-parse "v0.9.0_zig0.17^{commit}")" "${COMMITS[@]}")
LAST=$(git rev-parse "v0.9.1_zig0.17^{commit}")
echo "== ${#COMMITS[@]} runtime points (v0.9.0 first)"

emit() { # zebradir outdir
  mkdir -p "$2"; cp "$SRC/1.zbr" "$2/app.zbr"
  (cd "$2" && "$1/zebra" --release --emit-zig --output-dir zout app.zbr >/dev/null)
}
emit "$ZA" "$W/eA"
emit "$ZB" "$W/eB"

cp -r "$ZA" "$W/R"
ARGS=()
i=0
for c in "${COMMITS[@]}"; do
  tag=$(printf 'r%02d_%s' "$i" "${c:0:7}")
  git show "$c:selfhost/stdlib_preamble.zig" > "$W/R/stdlib_preamble.zig"
  if ! emit "$W/R" "$W/e_$tag" 2> "$W/$tag.err"; then
    echo "== $tag ($(git log -1 --format=%s "$c" | cut -c1-70)): 0.9.0 compiler cannot emit this preamble"
    head -5 "$W/$tag.err"; i=$((i+1)); continue
  fi
  d=$W/b_$tag; mkdir -p "$d"
  cp "$W/eA/zout/"* "$d/"
  cp "$W/e_$tag/zout/zebra_rt.zig" "$d/zebra_rt.zig"
  if [ $i -eq 0 ]; then
    if cmp -s "$d/zebra_rt.zig" "$W/eA/zout/zebra_rt.zig"; then echo "== control: v0.9.0 preamble gives 0.9.0's runtime byte for byte"
    else echo "== CONTROL FAILED: v0.9.0 preamble does not reproduce 0.9.0's runtime"; exit 1; fi
  fi
  if [ "$c" = "$LAST" ]; then
    if cmp -s "$d/zebra_rt.zig" "$W/eB/zout/zebra_rt.zig"; then echo "== control: v0.9.1 preamble gives 0.9.1's runtime byte for byte"
    else echo "== control: v0.9.1 preamble via the 0.9.0 compiler differs from 0.9.1's runtime in $(diff "$d/zebra_rt.zig" "$W/eB/zout/zebra_rt.zig" | grep -c '^[<>]') lines"; fi
  fi
  if "$ZA/zig/zig" build-exe "$d/app.zig" -OReleaseFast -lc -mcpu=broadwell \
       -femit-bin="$W/bin/$tag" --cache-dir "$W/cache" 2> "$W/$tag.berr"; then
    (cd "$SRC" && "$W/bin/$tag" sample 10 | diff -q - sample_10_out >/dev/null && "$W/bin/$tag" canada 3 | diff -q - canada_3_out >/dev/null) \
      && ARGS+=("$tag=$W/bin/$tag") \
      || echo "== $tag: wrong output, not timed"
  else
    echo "== $tag ($(git log -1 --format=%s "$c" | cut -c1-70)): does not build with 0.9.0's app.zig"
    grep -m3 'error:' "$W/$tag.berr" || true
  fi
  i=$((i+1))
done
echo "== commit list"
i=0; for c in "${COMMITS[@]}"; do printf 'r%02d %s %s\n' "$i" "${c:0:7}" "$(git log -1 --format=%s "$c" | cut -c1-90)"; i=$((i+1)); done

"$ZB/zig/zig" build-exe "$W/eB/zout/app.zig" -OReleaseFast -lc -mcpu=broadwell -femit-bin="$W/bin/BB" --cache-dir "$W/cache"
python3 "$HERE/ab.py" "${AB_N:-11}" "$SRC" "${ARGS[@]}" "BB=$W/bin/BB"
