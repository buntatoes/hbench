const std = @import("std");

const CORPUS_LEN: usize = 16 * 1024 * 1024;
const HASH_SIZE: usize = 65536;
const MAX_DIST: usize = 32767;
const MAX_MATCH: usize = 131;

inline fn loadU32Le(p: [*]const u8) u32 {
    return @as(u32, p[0]) | (@as(u32, p[1]) << 8) | (@as(u32, p[2]) << 16) | (@as(u32, p[3]) << 24);
}

inline fn hash4(v: u32) usize {
    return @as(usize, (v *% 2654435761) >> 16);
}

fn lz77Compress(alloc: std.mem.Allocator, src: []const u8, dst: []u8) !usize {
    const ht = try alloc.alloc(u32, HASH_SIZE);
    defer alloc.free(ht);
    @memset(ht, 0xFFFFFFFF);

    const n = src.len;
    var ip: usize = 0;
    var op: usize = 0;
    var lit_start: usize = 0;

    while (ip + 4 <= n) {
        const h = hash4(loadU32Le(src.ptr + ip));
        const cand = ht[h];
        ht[h] = @intCast(ip);

        var best_len: usize = 0;
        var best_dist: usize = 0;
        if (cand != 0xFFFFFFFF and ip > @as(usize, cand) and (ip - @as(usize, cand)) <= MAX_DIST) {
            const c_idx: usize = @intCast(cand);
            const dist = ip - c_idx;
            const max_l = @min(n - ip, MAX_MATCH);
            var mlen: usize = 0;
            while (mlen < max_l and src[c_idx + mlen] == src[ip + mlen]) {
                mlen += 1;
            }
            if (mlen >= 4) {
                best_len = mlen;
                best_dist = dist;
            }
        }

        if (best_len >= 4) {
            while (lit_start < ip) {
                const chunk = @min(ip - lit_start, 128);
                dst[op] = @intCast(chunk - 1);
                op += 1;
                @memcpy(dst[op .. op + chunk], src[lit_start .. lit_start + chunk]);
                op += chunk;
                lit_start += chunk;
            }
            dst[op] = @intCast(128 + (best_len - 4));
            dst[op + 1] = @truncate(best_dist);
            dst[op + 2] = @truncate(best_dist >> 8);
            op += 3;

            const next_ip = ip + best_len;
            var cur = ip + 1;
            while (cur < next_ip and cur + 4 <= n) : (cur += 1) {
                ht[hash4(loadU32Le(src.ptr + cur))] = @intCast(cur);
            }
            ip = next_ip;
            lit_start = ip;
        } else {
            ip += 1;
        }
    }

    while (lit_start < n) {
        const chunk = @min(n - lit_start, 128);
        dst[op] = @intCast(chunk - 1);
        op += 1;
        @memcpy(dst[op .. op + chunk], src[lit_start .. lit_start + chunk]);
        op += chunk;
        lit_start += chunk;
    }

    return op;
}

fn lz77Decompress(src: []const u8, dst: []u8) usize {
    var ip: usize = 0;
    var op: usize = 0;
    while (ip < src.len) {
        const tag = src[ip];
        ip += 1;
        if (tag < 128) {
            const len: usize = @as(usize, tag) + 1;
            @memcpy(dst[op .. op + len], src[ip .. ip + len]);
            ip += len;
            op += len;
        } else {
            const len: usize = @as(usize, tag - 128) + 4;
            const dist: usize = @as(usize, src[ip]) | (@as(usize, src[ip + 1]) << 8);
            ip += 2;
            const match_pos = op - dist;
            for (0..len) |k| {
                dst[op + k] = dst[match_pos + k];
            }
            op += len;
        }
    }
    return op;
}

pub fn main() !void {
    const alloc = std.heap.smp_allocator;
    const src = try alloc.alloc(u8, CORPUS_LEN);
    defer alloc.free(src);
    const comp = try alloc.alloc(u8, CORPUS_LEN + CORPUS_LEN / 32 + 64);
    defer alloc.free(comp);
    const dec = try alloc.alloc(u8, CORPUS_LEN);
    defer alloc.free(dec);

    const phrase = "GET /api/v2/telemetry/frame?engine=bitters&shader=spirv16&pass=deferred HTTP/1.1\n";
    var rng: u64 = 0x123456789ABCDEF0;
    var pos: usize = 0;
    while (pos < CORPUS_LEN) {
        rng +%= 0x9E3779B97F4A7C15;
        var z = rng;
        z = (z ^ (z >> 30)) *% 0xBF58476D1CE4E5B9;
        z = (z ^ (z >> 27)) *% 0x94D049BB133111EB;
        z = z ^ (z >> 31);
        if ((z & 3) != 0) {
            const take = @min(CORPUS_LEN - pos, phrase.len);
            @memcpy(src[pos .. pos + take], phrase[0..take]);
            if (take > 12) {
                src[pos + 11] = '0' + @as(u8, @truncate((z >> 4) & 7));
            }
            pos += take;
        } else {
            const run = @min(CORPUS_LEN - pos, 8 + @as(usize, @intCast((z >> 8) & 15)));
            for (0..run) |k| {
                const shift: u6 = @intCast((k & 7) * 8);
                src[pos + k] = @truncate((z >> shift) ^ (pos + k));
            }
            pos += run;
        }
    }

    const comp_len = try lz77Compress(alloc, src, comp);
    const dec_len = lz77Decompress(comp[0..comp_len], dec);
    if (dec_len != CORPUS_LEN or !std.mem.eql(u8, src, dec)) return error.VerifyFailed;

    var h: u64 = 14695981039346656037;
    for (dec) |b| {
        h = (h ^ @as(u64, b)) *% 1099511628211;
    }

    var buf: [160]u8 = undefined;
    const line = try std.fmt.bufPrint(&buf, "RESULT={d}:{d}\n", .{ comp_len, h });
    try std.Io.File.stdout().writeStreamingAll(std.Io.Threaded.global_single_threaded.io(), line);
}
