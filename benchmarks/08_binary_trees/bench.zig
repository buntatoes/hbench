const std = @import("std");

const Node = struct {
    left: ?*Node,
    right: ?*Node,
};

fn makeTree(alloc: std.mem.Allocator, depth: i32) !*Node {
    const n = try alloc.create(Node);
    if (depth > 0) {
        n.left = try makeTree(alloc, depth - 1);
        n.right = try makeTree(alloc, depth - 1);
    } else {
        n.left = null;
        n.right = null;
    }
    return n;
}

fn checkTree(n: *const Node) i64 {
    if (n.left == null) return 1;
    return 1 + checkTree(n.left.?) + checkTree(n.right.?);
}

fn freeTree(alloc: std.mem.Allocator, n: *Node) void {
    if (n.left) |l| {
        freeTree(alloc, l);
        freeTree(alloc, n.right.?);
    }
    alloc.destroy(n);
}

pub fn main() !void {
    const alloc = std.heap.smp_allocator;
    const min_depth: i32 = 4;
    const max_depth: i32 = 16;
    const stretch_depth: i32 = max_depth + 1;

    const stretch = try makeTree(alloc, stretch_depth);
    const stretch_check = checkTree(stretch);
    freeTree(alloc, stretch);

    const long_lived = try makeTree(alloc, max_depth);

    var total_check: i64 = 0;
    var depth: i32 = min_depth;
    while (depth <= max_depth) : (depth += 2) {
        const shift: u5 = @intCast(max_depth - depth + min_depth);
        const iterations: usize = @as(usize, 1) << shift;
        var check: i64 = 0;
        for (0..iterations) |_| {
            const t = try makeTree(alloc, depth);
            check += checkTree(t);
            freeTree(alloc, t);
        }
        total_check += check;
    }

    const long_check = checkTree(long_lived);
    freeTree(alloc, long_lived);

    var buf: [160]u8 = undefined;
    const line = try std.fmt.bufPrint(&buf, "RESULT={d}:{d}:{d}\n", .{ stretch_check, total_check, long_check });
    try std.Io.File.stdout().writeStreamingAll(std.Io.Threaded.global_single_threaded.io(), line);
}
