#!/usr/bin/bash
# Zebra (https://zebralang.org): the release tarball bundles the Zig it was built with.
set -euo pipefail
REL=v0.9.0_zig0.17
DIST=zebra-0.9.0_zig0.17-linux-x86_64
curl --fail --location --retry 3 -o /tmp/zebra.tar.gz \
  "https://github.com/torial/zebra-language/releases/download/$REL/$DIST.tar.gz"
echo "221de2f20470ca451d6765c33f6ce211c0d1ad201ec926a4c50fddd4a6a231af  /tmp/zebra.tar.gz" | sha256sum -c -
tar -xzf /tmp/zebra.tar.gz -C "$HOME"
echo "PATH=$HOME/$DIST:$HOME/$DIST/zig:\$PATH" >> "$PROFILE"
"$HOME/$DIST/zebra" --version
