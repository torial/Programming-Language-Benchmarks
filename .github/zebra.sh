#!/usr/bin/bash
# Zebra (https://zebralang.org): the release tarball bundles the Zig it was built with.
set -euo pipefail
REL=v0.9.2_zig0.17
DIST=zebra-0.9.2_zig0.17-linux-x86_64
curl --fail --location --retry 3 -o /tmp/zebra.tar.gz \
  "https://github.com/torial/zebra-language/releases/download/$REL/$DIST.tar.gz"
echo "7b9a696d55dbb662eed6df6fffd8c6731e41f40a91eb9522ea3f1ac5bdddadf7  /tmp/zebra.tar.gz" | sha256sum -c -
tar -xzf /tmp/zebra.tar.gz -C "$HOME"
echo "PATH=$HOME/$DIST:$HOME/$DIST/zig:\$PATH" >> "$PROFILE"
"$HOME/$DIST/zebra" --version
