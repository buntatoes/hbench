const std = @import("std");

const WIDTH: usize = 4096;
const HEIGHT: usize = 4096;
const MAX_ITER: u32 = 256;
const THREADS: usize = 16;

const WorkerArgs = struct {
    tid: usize,
    img: []u8,
    inside: u64 = 0,
    iters: u64 = 0,
    hash: u64 = 0,
};

fn worker(w: *WorkerArgs) void {
    const row_bytes = WIDTH >> 3;
    const inv_w: f64 = 2.0 / @as(f64, @floatFromInt(WIDTH));
    const inv_h: f64 = 2.0 / @as(f64, @floatFromInt(HEIGHT));
    var inside: u64 = 0;
    var total_iters: u64 = 0;
    var xor_hash: u64 = 0;

    var y: usize = w.tid;
    while (y < HEIGHT) : (y += THREADS) {
        const ci = @as(f64, @floatFromInt(y)) * inv_h - 1.0;
        const row = w.img[y * row_bytes .. (y + 1) * row_bytes];
        var byte_acc: u8 = 0;
        var rh: u64 = 14695981039346656037 ^ (@as(u64, y + 1) *% 0x9E3779B97F4A7C15);
        for (0..WIDTH) |x| {
            const cr = @as(f64, @floatFromInt(x)) * inv_w - 1.5;
            var zr: f64 = 0.0;
            var zi: f64 = 0.0;
            var iter: u32 = 0;
            while (iter < MAX_ITER) : (iter += 1) {
                const zr2 = zr * zr;
                const zi2 = zi * zi;
                if (zr2 + zi2 > 4.0) break;
                zi = 2.0 * zr * zi + ci;
                zr = zr2 - zi2 + cr;
            }
            total_iters += iter;
            byte_acc <<= 1;
            if (iter == MAX_ITER) {
                byte_acc |= 1;
                inside += 1;
            }
            if ((x & 7) == 7) {
                row[x >> 3] = byte_acc;
                rh = (rh ^ @as(u64, byte_acc)) *% 1099511628211;
                byte_acc = 0;
            }
        }
        xor_hash ^= rh;
    }

    w.inside = inside;
    w.iters = total_iters;
    w.hash = xor_hash;
}

pub fn main() !void {
    const alloc = std.heap.smp_allocator;
    const total = (WIDTH >> 3) * HEIGHT;
    const img = try alloc.alloc(u8, total);
    defer alloc.free(img);

    var threads: [THREADS]std.Thread = undefined;
    var args: [THREADS]WorkerArgs = undefined;
    for (0..THREADS) |i| {
        args[i] = .{ .tid = i, .img = img };
        threads[i] = try std.Thread.spawn(.{}, worker, .{&args[i]});
    }

    var inside: u64 = 0;
    var iters: u64 = 0;
    var hash: u64 = 0;
    for (0..THREADS) |i| {
        threads[i].join();
        inside += args[i].inside;
        iters += args[i].iters;
        hash ^= args[i].hash;
    }

    var buf: [160]u8 = undefined;
    const line = try std.fmt.bufPrint(&buf, "RESULT={d}:{d}:{d}\n", .{ inside, iters, hash });
    try std.Io.File.stdout().writeStreamingAll(std.Io.Threaded.global_single_threaded.io(), line);
}
