const std = @import("std");
const print = @import("print.zig");

pub fn main(init: std.process.Init) !void {
    print.init(init);
    defer print.flush();
    if (print.arg(1)) |name| {
        try print.printFmt("Hello world {s}!\n", .{name});
    } else {
        try print.printFmt("Hello world!\n", .{});
    }
}
