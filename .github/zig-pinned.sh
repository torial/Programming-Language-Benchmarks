#!/usr/bin/sh
# Fork-only: the suite's Zig programs use the std API of Zig 0.14 (std.io.getStdOut and
# friends, removed in 0.15), and the snap channel zig.sh installs is now 0.17. Pin the
# release the programs were last updated for (2025-04, Zig 0.14.x) for the `zig` language
# only; C, C++ and V keep zig.sh for `zig cc`.
set -e
VER=0.14.1
SHA=24aeeec8af16c381934a6cd7d95c807a8cb2cf7df9fa40d359aa884195c4716c
DIR="zig-x86_64-linux-$VER"
cd "$HOME"
curl -fsSL --retry 3 -o zig.tar.xz "https://ziglang.org/download/$VER/$DIR.tar.xz"
echo "$SHA  zig.tar.xz" | sha256sum -c -
tar -xJf zig.tar.xz
echo "PATH=$HOME/$DIR:\$PATH" >> "$PROFILE"
"$HOME/$DIR/zig" version
