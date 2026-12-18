const std = @import("std");

const MIN_DEPTH: i32 = 4;
const MAX_DEPTH: i32 = 16;
const ROUNDS: usize = 2;
const THREADS: usize = 16;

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

const WorkerArgs = struct {
    sum: i64 = 0,
};

fn worker(w: *WorkerArgs) void {
    const alloc = std.heap.smp_allocator;
    var sum: i64 = 0;
    for (0..ROUNDS) |_| {
        var depth: i32 = MIN_DEPTH;
        while (depth <= MAX_DEPTH) : (depth += 2) {
            const shift: u5 = @intCast(MAX_DEPTH - depth + MIN_DEPTH);
            const iters: usize = (@as(usize, 1) << shift) / THREADS;
            for (0..iters) |_| {
                const t = makeTree(alloc, depth) catch unreachable;
                sum += checkTree(t);
                freeTree(alloc, t);
            }
        }
    }
    w.sum = sum;
}

pub fn main() !void {
    const alloc = std.heap.smp_allocator;
    const stretch_depth: i32 = MAX_DEPTH + 1;
    const stretch = try makeTree(alloc, stretch_depth);
    const stretch_check = checkTree(stretch);
    freeTree(alloc, stretch);

    const long_lived = try makeTree(alloc, MAX_DEPTH);

    var threads: [THREADS]std.Thread = undefined;
    var args: [THREADS]WorkerArgs = undefined;
    for (0..THREADS) |t| {
        args[t] = .{};
        threads[t] = try std.Thread.spawn(.{}, worker, .{&args[t]});
    }

    var total_check: i64 = 0;
    for (0..THREADS) |t| {
        threads[t].join();
        total_check += args[t].sum;
    }

    const long_check = checkTree(long_lived);
    freeTree(alloc, long_lived);

    var buf: [160]u8 = undefined;
    const line = try std.fmt.bufPrint(&buf, "RESULT={d}:{d}:{d}\n", .{ stretch_check, total_check, long_check });
    try std.Io.File.stdout().writeStreamingAll(std.Io.Threaded.global_single_threaded.io(), line);
}
