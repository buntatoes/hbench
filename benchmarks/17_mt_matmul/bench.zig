const std = @import("std");

const MAT_N: usize = 1024;
const THREADS: usize = 16;

const WorkerArgs = struct {
    r0: usize,
    r1: usize,
    a: []const f64,
    b: []const f64,
    c: []f64,
};

fn worker(w: *const WorkerArgs) void {
    const n = MAT_N;
    for (w.r0..w.r1) |i| {
        const ci = w.c[i * n .. i * n + n];
        @memset(ci, 0.0);
        const ai = w.a[i * n .. i * n + n];
        for (0..n) |k| {
            const aik = ai[k];
            const bk = w.b[k * n .. k * n + n];
            for (0..n) |j| {
                ci[j] += aik * bk[j];
            }
        }
    }
}

pub fn main() !void {
    const alloc = std.heap.smp_allocator;
    const n = MAT_N;
    const nn = n * n;
    const a = try alloc.alloc(f64, nn);
    defer alloc.free(a);
    const b = try alloc.alloc(f64, nn);
    defer alloc.free(b);
    const c = try alloc.alloc(f64, nn);
    defer alloc.free(c);

    for (0..n) |i| {
        for (0..n) |j| {
            const va: f64 = @floatFromInt((i * 131 + j * 17) % 1024);
            const vb: f64 = @floatFromInt((i * 37 + j * 97) % 1024);
            a[i * n + j] = (va - 512.0) / 512.0;
            b[i * n + j] = (vb - 512.0) / 512.0;
        }
    }

    var threads: [THREADS]std.Thread = undefined;
    var args: [THREADS]WorkerArgs = undefined;
    const rows_per = n / THREADS;
    for (0..THREADS) |t| {
        args[t] = .{
            .r0 = t * rows_per,
            .r1 = (t + 1) * rows_per,
            .a = a,
            .b = b,
            .c = c,
        };
        threads[t] = try std.Thread.spawn(.{}, worker, .{&args[t]});
    }
    for (0..THREADS) |t| {
        threads[t].join();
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
    var buf: [128]u8 = undefined;
    const line = try std.fmt.bufPrint(&buf, "RESULT={d}:{d}\n", .{ tr, sp });
    try std.Io.File.stdout().writeStreamingAll(std.Io.Threaded.global_single_threaded.io(), line);
}
