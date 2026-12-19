//! Output and argument helpers shared by the Zig programs (Zig 0.16 and later).
//!
//! Started from the print.zig of upstream PR #488 (marcinmachura), which moved the
//! programs off std.io for Zig 0.15. Zig 0.16 then replaced std.process.args() and the
//! File API with std.process.Init and std.Io, so this file now owns both the arguments
//! and one buffered stdout writer.
//!
//! Usage: pub fn main(init: std.process.Init) !void {
//!            print.init(init);
//!            defer print.flush();
//!            const n = try print.argInt(usize, 1, 10);
//!            try print.printFmt("{d}\n", .{n});
//!        }

const std = @import("std");

var out_buf: [64 * 1024]u8 = undefined;
var out_file_writer: std.Io.File.Writer = undefined;
var args: []const [:0]const u8 = &.{};

/// The program's Io, for programs that read files.
pub var io: std.Io = undefined;

/// Bind stdout and the command line. Call first in main.
pub fn init(i: std.process.Init) void {
    io = i.io;
    out_file_writer = std.Io.File.stdout().writerStreaming(i.io, &out_buf);
    args = i.minimal.args.toSlice(i.arena.allocator()) catch @panic("out of memory reading arguments");
}

/// The buffered stdout writer. Everything written here is sent by flush().
pub fn stdout() *std.Io.Writer {
    return &out_file_writer.interface;
}

/// Formatted print to the buffered stdout.
pub fn printFmt(comptime fmt: []const u8, a: anytype) !void {
    try stdout().print(fmt, a);
}

/// Write bytes to the buffered stdout.
pub fn write(bytes: []const u8) !void {
    try stdout().writeAll(bytes);
}

/// Send what is buffered. Call before main returns (a `defer` does it).
pub fn flush() void {
    stdout().flush() catch @panic("cannot write to stdout");
}

/// Command-line argument `i` (0 is the program), or null when there is none.
pub fn arg(i: usize) ?[:0]const u8 {
    return if (i < args.len) args[i] else null;
}

/// Command-line argument `i` parsed as an integer, or `default` when there is none.
pub fn argInt(comptime T: type, i: usize, default: T) !T {
    const a = arg(i) orelse return default;
    return try std.fmt.parseInt(T, a, 10);
}
