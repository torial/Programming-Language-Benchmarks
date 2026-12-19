#!/usr/bin/sh
# Fork-only: the `zig` language entry builds with a pinned official Zig release. The
# programs were ported to the Zig 0.16+ std (std.process.Init, std.Io) starting from
# upstream PR #488's Zig 0.15 port; the snap channel zig.sh installs moves on its own,
# so C, C++ and V keep zig.sh for `zig cc` and only the Zig programs use this pin.
# sha256 from https://ziglang.org/download/index.json ("0.17.1" / "x86_64-linux").
set -e
VER=0.17.1
SHA=3581863e3cbcfd0fce0efc682ce7e9e93da96668a977791d356a26d2a7e9b17a
DIR="zig-x86_64-linux-$VER"
cd "$HOME"
curl -fsSL --retry 3 -o zig.tar.xz "https://ziglang.org/download/$VER/$DIR.tar.xz"
echo "$SHA  zig.tar.xz" | sha256sum -c -
tar -xJf zig.tar.xz
echo "PATH=$HOME/$DIR:\$PATH" >> "$PROFILE"
"$HOME/$DIR/zig" version
