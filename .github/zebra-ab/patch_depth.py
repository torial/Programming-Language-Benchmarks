"""Patch a 0.9.1 stdlib_preamble.zig: Json.parse checks the 256-level limit inside the
parser (_json_parse_node's recursion) instead of pre-scanning the whole text with
_json_depth_ok. Level counting is unchanged: a top-level scalar is level 0 and each
array or object opens one level. usage: patch_depth.py PREAMBLE"""
import sys

p = sys.argv[1]
s = open(p, encoding="utf-8").read()


def rep(old, new, count=1):
    global s
    n = s.count(old)
    if n != count:
        sys.exit(f"patch_depth: expected {count} of {old!r}, found {n}")
    s = s.replace(old, new)


rep("tok: std.json.Token, max: usize) anyerror!*_ZbrJsonNode {\n    switch (tok) {",
    "tok: std.json.Token, max: usize, depth: usize) anyerror!*_ZbrJsonNode {\n    switch (tok) {")
rep("        .array_begin => {\n            const n = _json_new(",
    "        .array_begin => {\n            if (depth >= _json_max_depth) return error.SyntaxError;\n            const n = _json_new(")
rep("        .object_begin => {\n            const n = _json_new(",
    "        .object_begin => {\n            if (depth >= _json_max_depth) return error.SyntaxError;\n            const n = _json_new(")
rep("const c = try _json_parse_node(sc, a, t, max);",
    "const c = try _json_parse_node(sc, a, t, max, depth + 1);")
rep("const c = try _json_parse_node(sc, a, try sc.nextAllocMax(a, .alloc_always, max), max);",
    "const c = try _json_parse_node(sc, a, try sc.nextAllocMax(a, .alloc_always, max), max, depth + 1);")
rep("    if (!_json_depth_ok(src)) return null;\n    const a = _allocator;",
    "    const a = _allocator;")
rep("const n = _json_parse_node(&sc, a, first, src.len) catch return null;",
    "const n = _json_parse_node(&sc, a, first, src.len, 0) catch return null;")
open(p, "w", encoding="utf-8", newline="\n").write(s)
print("patch_depth: patched", p)
