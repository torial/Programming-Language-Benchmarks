const std = @import("std");
const print = @import("print.zig");
const DynamicBitSet = std.bit_set.DynamicBitSet;

const global_allocator = std.heap.c_allocator;


fn nsieve(n: usize) !void {
    var count: usize = 0;
    var flags = try DynamicBitSet.initEmpty(global_allocator, n);
    defer flags.deinit();
    var i: usize = 2;
    while (i < n) : (i += 1) {
        if (!flags.isSet(i)) {
            count += 1;
            var j: usize = i << 1;
            while (j < n) : (j += i) {
                flags.set(j);
            }
        }
    }
    try print.printFmt("Primes up to {d:8} {d:8}\n", .{ n, count });
}

pub fn main(init: std.process.Init) !void {
    print.init(init);
    defer print.flush();
    const n = try get_n();
    var i: u6 = 0;
    while (i < 3) : (i += 1) {
        const base: usize = 10000;
        try nsieve(base << (n - i));
    }
}

fn get_n() !u6 {
    return try print.argInt(u6, 1, 4);
}
