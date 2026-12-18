const std = @import("std");

const MatmulResult = struct {
    trace: i64,
    sample: i64,
};

fn runMatmul(alloc: std.mem.Allocator, n: usize) !MatmulResult {
    const nn = n * n;
    const a = try alloc.alloc(f64, nn);
    defer alloc.free(a);
    const b = try alloc.alloc(f64, nn);
    defer alloc.free(b);
    const c = try alloc.alloc(f64, nn);
    defer alloc.free(c);
    @memset(c, 0.0);

    for (0..n) |i| {
        for (0..n) |j| {
            const va: f64 = @floatFromInt((i * 131 + j * 17) % 1024);
            const vb: f64 = @floatFromInt((i * 37 + j * 97) % 1024);
            a[i * n + j] = (va - 512.0) / 512.0;
            b[i * n + j] = (vb - 512.0) / 512.0;
        }
    }

    for (0..n) |i| {
        const ci = c[i * n .. i * n + n];
        for (0..n) |k| {
            const aik = a[i * n + k];
            const bk = b[k * n .. k * n + n];
            for (0..n) |j| {
                ci[j] += aik * bk[j];
            }
        }
    }

    var trace: f64 = 0.0;
    for (0..n) |i| {
        trace += c[i * n + i];
    }
    var sample: f64 = 0.0;
    var idx: usize = 0;
    while (idx < nn) : (idx += 7) {
        sample += c[idx];
    }

    const tr: i64 = @intFromFloat(trace * 1_000_000.0 + (if (trace < 0.0) @as(f64, -0.5) else @as(f64, 0.5)));
    const sp: i64 = @intFromFloat(sample * 1_000_000.0 + (if (sample < 0.0) @as(f64, -0.5) else @as(f64, 0.5)));
    return .{ .trace = tr, .sample = sp };
}

pub fn main() !void {
    const res = try runMatmul(std.heap.smp_allocator, 512);
    var buf: [128]u8 = undefined;
    const line = try std.fmt.bufPrint(&buf, "RESULT={d}:{d}\n", .{ res.trace, res.sample });
    try std.Io.File.stdout().writeStreamingAll(std.Io.Threaded.global_single_threaded.io(), line);
}
