const std = @import("std");

const K = [64]u32{
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
};

inline fn rotr32(x: u32, comptime n: u5) u32 {
    return std.math.rotr(u32, x, n);
}

const Sha256 = struct {
    h: [8]u32,
    buf: [64]u8,
    buf_len: usize,
    total_len: u64,

    fn init() Sha256 {
        return .{
            .h = .{
                0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
                0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
            },
            .buf = undefined,
            .buf_len = 0,
            .total_len = 0,
        };
    }

    fn compress(self: *Sha256, blk: *const [64]u8) void {
        var w: [64]u32 = undefined;
        for (0..16) |i| {
            w[i] = (@as(u32, blk[i * 4]) << 24) |
                (@as(u32, blk[i * 4 + 1]) << 16) |
                (@as(u32, blk[i * 4 + 2]) << 8) |
                @as(u32, blk[i * 4 + 3]);
        }
        for (16..64) |i| {
            const s0 = rotr32(w[i - 15], 7) ^ rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
            const s1 = rotr32(w[i - 2], 17) ^ rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
            w[i] = w[i - 16] +% s0 +% w[i - 7] +% s1;
        }

        var a = self.h[0];
        var b = self.h[1];
        var c = self.h[2];
        var d = self.h[3];
        var e = self.h[4];
        var f = self.h[5];
        var g = self.h[6];
        var h = self.h[7];

        for (0..64) |i| {
            const s1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
            const ch = (e & f) ^ ((~e) & g);
            const t1 = h +% s1 +% ch +% K[i] +% w[i];
            const s0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
            const maj = (a & b) ^ (a & c) ^ (b & c);
            const t2 = s0 +% maj;
            h = g;
            g = f;
            f = e;
            e = d +% t1;
            d = c;
            c = b;
            b = a;
            a = t1 +% t2;
        }

        self.h[0] +%= a;
        self.h[1] +%= b;
        self.h[2] +%= c;
        self.h[3] +%= d;
        self.h[4] +%= e;
        self.h[5] +%= f;
        self.h[6] +%= g;
        self.h[7] +%= h;
    }

    fn update(self: *Sha256, data: []const u8) void {
        self.total_len += data.len;
        var off: usize = 0;
        if (self.buf_len > 0) {
            const need = 64 - self.buf_len;
            const take = @min(data.len, need);
            @memcpy(self.buf[self.buf_len .. self.buf_len + take], data[0..take]);
            self.buf_len += take;
            off += take;
            if (self.buf_len == 64) {
                self.compress(&self.buf);
                self.buf_len = 0;
            }
        }
        while (off + 64 <= data.len) : (off += 64) {
            self.compress(data[off..][0..64]);
        }
        if (off < data.len) {
            const rem = data.len - off;
            @memcpy(self.buf[self.buf_len .. self.buf_len + rem], data[off..]);
            self.buf_len += rem;
        }
    }

    fn finish(self: *Sha256) [32]u8 {
        const bits: u64 = self.total_len * 8;
        self.buf[self.buf_len] = 0x80;
        self.buf_len += 1;
        if (self.buf_len > 56) {
            while (self.buf_len < 64) : (self.buf_len += 1) {
                self.buf[self.buf_len] = 0;
            }
            self.compress(&self.buf);
            self.buf_len = 0;
        }
        while (self.buf_len < 56) : (self.buf_len += 1) {
            self.buf[self.buf_len] = 0;
        }
        for (0..8) |i| {
            const shift: u6 = @intCast(56 - i * 8);
            self.buf[56 + i] = @truncate(bits >> shift);
        }
        self.compress(&self.buf);
        var out: [32]u8 = undefined;
        for (0..8) |i| {
            out[i * 4] = @truncate(self.h[i] >> 24);
            out[i * 4 + 1] = @truncate(self.h[i] >> 16);
            out[i * 4 + 2] = @truncate(self.h[i] >> 8);
            out[i * 4 + 3] = @truncate(self.h[i]);
        }
        return out;
    }
};

pub fn main() !void {
    const alloc = std.heap.smp_allocator;
    const chunk_len: usize = 1048576;
    const chunk = try alloc.alloc(u8, chunk_len);
    defer alloc.free(chunk);
    for (0..chunk_len) |i| {
        chunk[i] = @truncate((i *% 31 +% 17) ^ (i >> 7));
    }

    var st = Sha256.init();
    for (0..128) |_| {
        st.update(chunk);
    }
    const digest = st.finish();

    const hex = "0123456789abcdef";
    var out: [7 + 64 + 1]u8 = undefined;
    @memcpy(out[0..7], "RESULT=");
    for (0..32) |i| {
        out[7 + i * 2] = hex[digest[i] >> 4];
        out[7 + i * 2 + 1] = hex[digest[i] & 0x0f];
    }
    out[71] = '\n';
    try std.Io.File.stdout().writeStreamingAll(std.Io.Threaded.global_single_threaded.io(), &out);
}
