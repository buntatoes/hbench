const std = @import("std");

const IV = [8]u32{
    0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
    0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19,
};

const MSG_PERM = [16]usize{ 2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8 };

const FLAG_CHUNK_START: u32 = 1;
const FLAG_CHUNK_END: u32 = 2;
const FLAG_PARENT: u32 = 4;
const FLAG_ROOT: u32 = 8;

inline fn rotr32(x: u32, comptime n: u5) u32 {
    return std.math.rotr(u32, x, n);
}

inline fn loadU32Le(p: [*]const u8) u32 {
    return @as(u32, p[0]) | (@as(u32, p[1]) << 8) | (@as(u32, p[2]) << 16) | (@as(u32, p[3]) << 24);
}

inline fn gFn(st: *[16]u32, comptime a: usize, comptime b: usize, comptime c: usize, comptime d: usize, mx: u32, my: u32) void {
    st[a] = st[a] +% st[b] +% mx;
    st[d] = rotr32(st[d] ^ st[a], 16);
    st[c] = st[c] +% st[d];
    st[b] = rotr32(st[b] ^ st[c], 12);
    st[a] = st[a] +% st[b] +% my;
    st[d] = rotr32(st[d] ^ st[a], 8);
    st[c] = st[c] +% st[d];
    st[b] = rotr32(st[b] ^ st[c], 7);
}

fn blake3Compress(
    cv: *const [8]u32,
    block_words: *const [16]u32,
    counter: u64,
    block_len: u32,
    flags: u32,
) [16]u32 {
    var st: [16]u32 = undefined;
    var m: [16]u32 = block_words.*;
    for (0..8) |i| st[i] = cv[i];
    st[8] = IV[0];
    st[9] = IV[1];
    st[10] = IV[2];
    st[11] = IV[3];
    st[12] = @truncate(counter);
    st[13] = @truncate(counter >> 32);
    st[14] = block_len;
    st[15] = flags;

    for (0..7) |r| {
        gFn(&st, 0, 4, 8, 12, m[0], m[1]);
        gFn(&st, 1, 5, 9, 13, m[2], m[3]);
        gFn(&st, 2, 6, 10, 14, m[4], m[5]);
        gFn(&st, 3, 7, 11, 15, m[6], m[7]);
        gFn(&st, 0, 5, 10, 15, m[8], m[9]);
        gFn(&st, 1, 6, 11, 12, m[10], m[11]);
        gFn(&st, 2, 7, 8, 13, m[12], m[13]);
        gFn(&st, 3, 4, 9, 14, m[14], m[15]);
        if (r < 6) {
            var tmp: [16]u32 = undefined;
            for (0..16) |i| tmp[i] = m[MSG_PERM[i]];
            m = tmp;
        }
    }

    var out: [16]u32 = undefined;
    for (0..8) |i| {
        out[i] = st[i] ^ st[i + 8];
        out[i + 8] = st[i + 8] ^ cv[i];
    }
    return out;
}

fn hashChunk1024(chunk: [*]const u8, chunk_counter: u64) [8]u32 {
    var cv: [8]u32 = IV;
    var words: [16]u32 = undefined;
    for (0..16) |b| {
        const bp = chunk + b * 64;
        for (0..16) |i| words[i] = loadU32Le(bp + i * 4);
        var fl: u32 = 0;
        if (b == 0) fl |= FLAG_CHUNK_START;
        if (b == 15) fl |= FLAG_CHUNK_END;
        const out = blake3Compress(&cv, &words, chunk_counter, 64, fl);
        for (0..8) |i| cv[i] = out[i];
    }
    return cv;
}

pub fn main() !void {
    const alloc = std.heap.smp_allocator;
    const buf_len: usize = 1048576;
    const buf = try alloc.alloc(u8, buf_len);
    defer alloc.free(buf);
    for (0..buf_len) |i| {
        buf[i] = @truncate((i *% 31 +% 17) ^ (i >> 7));
    }

    var cv_stack: [54][8]u32 = undefined;
    var stack_len: usize = 0;
    var chunk_counter: u64 = 0;

    for (0..128) |_| {
        var off: usize = 0;
        while (off < buf_len) : (off += 1024) {
            var new_cv = hashChunk1024(buf.ptr + off, chunk_counter);
            chunk_counter += 1;
            var total_chunks = chunk_counter;
            while ((total_chunks & 1) == 0) {
                var words: [16]u32 = undefined;
                stack_len -= 1;
                for (0..8) |i| words[i] = cv_stack[stack_len][i];
                for (0..8) |i| words[8 + i] = new_cv[i];
                var fl: u32 = FLAG_PARENT;
                if (total_chunks == 131072 and stack_len == 0) fl |= FLAG_ROOT;
                const out = blake3Compress(&IV, &words, 0, 64, fl);
                for (0..8) |i| new_cv[i] = out[i];
                total_chunks >>= 1;
            }
            cv_stack[stack_len] = new_cv;
            stack_len += 1;
        }
    }

    var digest: [32]u8 = undefined;
    for (0..8) |i| {
        const w = cv_stack[0][i];
        digest[i * 4 + 0] = @truncate(w);
        digest[i * 4 + 1] = @truncate(w >> 8);
        digest[i * 4 + 2] = @truncate(w >> 16);
        digest[i * 4 + 3] = @truncate(w >> 24);
    }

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
