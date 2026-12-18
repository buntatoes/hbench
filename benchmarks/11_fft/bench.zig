const std = @import("std");

const FFT_N: usize = 262_144;
const FFT_PASSES: usize = 12;
const PI: f64 = 3.14159265358979323846;

fn fftInplace(re: []f64, im: []f64) void {
    const n = re.len;
    var j: usize = 0;
    for (1..n) |i| {
        var bit = n >> 1;
        while ((j & bit) != 0) {
            j ^= bit;
            bit >>= 1;
        }
        j ^= bit;
        if (i < j) {
            std.mem.swap(f64, &re[i], &re[j]);
            std.mem.swap(f64, &im[i], &im[j]);
        }
    }

    var len: usize = 2;
    while (len <= n) : (len <<= 1) {
        const half = len >> 1;
        const ang = -2.0 * PI / @as(f64, @floatFromInt(len));
        const wlen_r = @cos(ang);
        const wlen_i = @sin(ang);
        var i: usize = 0;
        while (i < n) : (i += len) {
            var wr: f64 = 1.0;
            var wi: f64 = 0.0;
            for (0..half) |k| {
                const u = i + k;
                const v = u + half;
                const vr = re[v] * wr - im[v] * wi;
                const vi = re[v] * wi + im[v] * wr;
                const ur = re[u];
                const ui = im[u];
                re[u] = ur + vr;
                im[u] = ui + vi;
                re[v] = ur - vr;
                im[v] = ui - vi;
                const nwr = wr * wlen_r - wi * wlen_i;
                const nwi = wr * wlen_i + wi * wlen_r;
                wr = nwr;
                wi = nwi;
            }
        }
    }
}

pub fn main() !void {
    const alloc = std.heap.smp_allocator;
    const re = try alloc.alloc(f64, FFT_N);
    defer alloc.free(re);
    const im = try alloc.alloc(f64, FFT_N);
    defer alloc.free(im);

    var sum_r: f64 = 0.0;
    var sum_i: f64 = 0.0;
    for (0..FFT_PASSES) |p| {
        for (0..FFT_N) |i| {
            const v1: f64 = @floatFromInt((i * 73 + p * 31 + 19) & 1023);
            const v2: f64 = @floatFromInt((i * 19 + p * 97 + 7) & 1023);
            re[i] = (v1 - 512.0) / 512.0;
            im[i] = (v2 - 512.0) / 1024.0;
        }
        fftInplace(re, im);
        var i: usize = 0;
        while (i < FFT_N) : (i += 17) {
            sum_r += re[i];
            sum_i += im[i];
        }
    }

    const qr: i64 = @intFromFloat(sum_r * 100.0 + (if (sum_r < 0.0) @as(f64, -0.5) else @as(f64, 0.5)));
    const qi: i64 = @intFromFloat(sum_i * 100.0 + (if (sum_i < 0.0) @as(f64, -0.5) else @as(f64, 0.5)));
    var buf: [128]u8 = undefined;
    const line = try std.fmt.bufPrint(&buf, "RESULT={d}:{d}\n", .{ qr, qi });
    try std.Io.File.stdout().writeStreamingAll(std.Io.Threaded.global_single_threaded.io(), line);
}
