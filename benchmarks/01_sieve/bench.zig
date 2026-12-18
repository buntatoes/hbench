const std = @import("std");

const SieveResult = struct {
    count: u64,
    xsum: u64,
};

fn runSieve(alloc: std.mem.Allocator, limit: usize) !SieveResult {
    const max_k: usize = (limit - 1) >> 1;
    const nbytes: usize = (max_k >> 3) + 1;
    const bits = try alloc.alloc(u8, nbytes);
    defer alloc.free(bits);
    @memset(bits, 0);

    var k: usize = 1;
    while (true) : (k += 1) {
        const p: usize = (k << 1) + 1;
        if (p * p > limit) break;
        if (((bits[k >> 3] >> @as(u3, @truncate(k))) & 1) == 0) {
            var j: usize = (p * p - 1) >> 1;
            while (j <= max_k) : (j += p) {
                bits[j >> 3] |= @as(u8, 1) << @as(u3, @truncate(j));
            }
        }
    }

    var count: u64 = 1;
    var xsum: u64 = 2;
    for (1..max_k + 1) |idx| {
        if (((bits[idx >> 3] >> @as(u3, @truncate(idx))) & 1) == 0) {
            count += 1;
            xsum ^= @as(u64, (idx << 1) + 1);
        }
    }

    return .{ .count = count, .xsum = xsum };
}

pub fn main() !void {
    const res = try runSieve(std.heap.smp_allocator, 100_000_000);
    var buf: [128]u8 = undefined;
    const line = try std.fmt.bufPrint(&buf, "RESULT={d}:{d}\n", .{ res.count, res.xsum });
    try std.Io.File.stdout().writeStreamingAll(std.Io.Threaded.global_single_threaded.io(), line);
}
