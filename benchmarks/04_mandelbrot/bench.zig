const std = @import("std");

const MandelbrotResult = struct {
    inside: u64,
    hash: u64,
};

fn runMandelbrot(alloc: std.mem.Allocator, w: usize, h: usize, max_iter: u32) !MandelbrotResult {
    const row_bytes = w >> 3;
    const img = try alloc.alloc(u8, row_bytes * h);
    defer alloc.free(img);
    @memset(img, 0);

    var inside: u64 = 0;
    const inv_w: f64 = 2.0 / @as(f64, @floatFromInt(w));
    const inv_h: f64 = 2.0 / @as(f64, @floatFromInt(h));

    for (0..h) |y| {
        const ci = @as(f64, @floatFromInt(y)) * inv_h - 1.0;
        const row = img[y * row_bytes .. (y + 1) * row_bytes];
        var byte_acc: u8 = 0;
        for (0..w) |x| {
            const cr = @as(f64, @floatFromInt(x)) * inv_w - 1.5;
            var zr: f64 = 0.0;
            var zi: f64 = 0.0;
            var iter: u32 = 0;
            while (iter < max_iter) : (iter += 1) {
                const zr2 = zr * zr;
                const zi2 = zi * zi;
                if (zr2 + zi2 > 4.0) break;
                zi = 2.0 * zr * zi + ci;
                zr = zr2 - zi2 + cr;
            }
            byte_acc <<= 1;
            if (iter == max_iter) {
                byte_acc |= 1;
                inside += 1;
            }
            if ((x & 7) == 7) {
                row[x >> 3] = byte_acc;
                byte_acc = 0;
            }
        }
    }

    var hash: u64 = 14695981039346656037;
    for (img) |b| {
        hash = (hash ^ @as(u64, b)) *% 1099511628211;
    }

    return .{ .inside = inside, .hash = hash };
}

pub fn main() !void {
    const res = try runMandelbrot(std.heap.smp_allocator, 2048, 2048, 256);
    var buf: [128]u8 = undefined;
    const line = try std.fmt.bufPrint(&buf, "RESULT={d}:{d}\n", .{ res.inside, res.hash });
    try std.Io.File.stdout().writeStreamingAll(std.Io.Threaded.global_single_threaded.io(), line);
}
