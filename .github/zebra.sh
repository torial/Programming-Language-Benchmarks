#!/usr/bin/bash
# Zebra (https://zebralang.org): the release tarball bundles the Zig it was built with.
set -euo pipefail
REL=v0.9.1_zig0.17
DIST=zebra-0.9.1_zig0.17-linux-x86_64
curl --fail --location --retry 3 -o /tmp/zebra.tar.gz \
  "https://github.com/torial/zebra-language/releases/download/$REL/$DIST.tar.gz"
echo "f7fac30be60b5a82f85e44ae9ad7ae6b0492298abf02bc811d15a7e24b996b38  /tmp/zebra.tar.gz" | sha256sum -c -
tar -xzf /tmp/zebra.tar.gz -C "$HOME"
echo "PATH=$HOME/$DIST:$HOME/$DIST/zig:\$PATH" >> "$PROFILE"
"$HOME/$DIST/zebra" --version
