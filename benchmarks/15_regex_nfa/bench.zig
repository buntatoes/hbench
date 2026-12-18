const std = @import("std");

const OP_CHAR: u8 = 0;
const OP_RANGE: u8 = 1;
const OP_ANY: u8 = 2;
const OP_SPLIT: u8 = 3;
const OP_JMP: u8 = 4;
const OP_MATCH: u8 = 5;

const Inst = struct {
    op: u8,
    c1: u8,
    c2: u8,
    pad: u8,
    x: u16,
    y: u16,
};

const PROG = [29]Inst{
    .{ .op = OP_SPLIT, .c1 = 0, .c2 = 0, .pad = 0, .x = 3, .y = 1 },
    .{ .op = OP_ANY, .c1 = 0, .c2 = 0, .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_JMP, .c1 = 0, .c2 = 0, .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_SPLIT, .c1 = 0, .c2 = 0, .pad = 0, .x = 4, .y = 8 },
    .{ .op = OP_CHAR, .c1 = 'e', .c2 = 0, .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_CHAR, .c1 = 'r', .c2 = 0, .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_CHAR, .c1 = 'r', .c2 = 0, .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_JMP, .c1 = 0, .c2 = 0, .pad = 0, .x = 12, .y = 0 },
    .{ .op = OP_CHAR, .c1 = 'w', .c2 = 0, .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_CHAR, .c1 = 'a', .c2 = 0, .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_CHAR, .c1 = 'r', .c2 = 0, .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_CHAR, .c1 = 'n', .c2 = 0, .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_RANGE, .c1 = '0', .c2 = '9', .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_SPLIT, .c1 = 0, .c2 = 0, .pad = 0, .x = 12, .y = 14 },
    .{ .op = OP_CHAR, .c1 = ':', .c2 = 0, .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_RANGE, .c1 = 'a', .c2 = 'z', .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_SPLIT, .c1 = 0, .c2 = 0, .pad = 0, .x = 15, .y = 17 },
    .{ .op = OP_SPLIT, .c1 = 0, .c2 = 0, .pad = 0, .x = 18, .y = 21 },
    .{ .op = OP_CHAR, .c1 = 'd', .c2 = 0, .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_CHAR, .c1 = 'x', .c2 = 0, .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_JMP, .c1 = 0, .c2 = 0, .pad = 0, .x = 23, .y = 0 },
    .{ .op = OP_CHAR, .c1 = 'v', .c2 = 0, .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_CHAR, .c1 = 'k', .c2 = 0, .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_SPLIT, .c1 = 0, .c2 = 0, .pad = 0, .x = 24, .y = 26 },
    .{ .op = OP_RANGE, .c1 = '0', .c2 = '9', .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_JMP, .c1 = 0, .c2 = 0, .pad = 0, .x = 27, .y = 0 },
    .{ .op = OP_RANGE, .c1 = 'a', .c2 = 'f', .pad = 0, .x = 0, .y = 0 },
    .{ .op = OP_SPLIT, .c1 = 0, .c2 = 0, .pad = 0, .x = 23, .y = 28 },
    .{ .op = OP_MATCH, .c1 = 0, .c2 = 0, .pad = 0, .x = 0, .y = 0 },
};

const NUM_STATES: usize = 29;
const NUM_LINES: u32 = 400_000;
const LINE_LEN: usize = 64;

inline fn addState(list: *[NUM_STATES]u16, len: *u32, visited: *[NUM_STATES]u32, gen: u32, pc: u16) void {
    var stack: [64]u16 = undefined;
    var sp: usize = 0;
    stack[sp] = pc;
    sp += 1;
    while (sp > 0) {
        sp -= 1;
        const s = stack[sp];
        if (visited[s] == gen) continue;
        visited[s] = gen;
        const op = PROG[s].op;
        if (op == OP_SPLIT) {
            stack[sp] = PROG[s].y;
            sp += 1;
            stack[sp] = PROG[s].x;
            sp += 1;
        } else if (op == OP_JMP) {
            stack[sp] = PROG[s].x;
            sp += 1;
        } else {
            list[len.*] = s;
            len.* += 1;
        }
    }
}

fn nfaMatch(line: *const [LINE_LEN]u8, visited: *[NUM_STATES]u32, gen_io: *u32) bool {
    var cur: [NUM_STATES]u16 = undefined;
    var nxt: [NUM_STATES]u16 = undefined;
    var cur_len: u32 = 0;
    gen_io.* +%= 1;
    var gen = gen_io.*;
    addState(&cur, &cur_len, visited, gen, 0);

    for (line) |ch| {
        var nxt_len: u32 = 0;
        gen_io.* +%= 1;
        gen = gen_io.*;
        for (0..cur_len) |k| {
            const s = cur[k];
            const op = PROG[s].op;
            if (op == OP_MATCH) {
                return true;
            } else if (op == OP_CHAR) {
                if (ch == PROG[s].c1) addState(&nxt, &nxt_len, visited, gen, s + 1);
            } else if (op == OP_RANGE) {
                if (ch >= PROG[s].c1 and ch <= PROG[s].c2) addState(&nxt, &nxt_len, visited, gen, s + 1);
            } else if (op == OP_ANY) {
                addState(&nxt, &nxt_len, visited, gen, s + 1);
            }
        }
        cur_len = nxt_len;
        for (0..cur_len) |k| cur[k] = nxt[k];
        if (cur_len == 0) return false;
    }

    for (0..cur_len) |k| {
        if (PROG[cur[k]].op == OP_MATCH) return true;
    }
    return false;
}

inline fn splitmix64(st: *u64) u64 {
    st.* +%= 0x9E3779B97F4A7C15;
    var z = st.*;
    z = (z ^ (z >> 30)) *% 0xBF58476D1CE4E5B9;
    z = (z ^ (z >> 27)) *% 0x94D049BB133111EB;
    return z ^ (z >> 31);
}

pub fn main() !void {
    var line: [LINE_LEN]u8 = undefined;
    var visited: [NUM_STATES]u32 = @splat(0);
    var gen: u32 = 0;
    var rng: u64 = 0xCAFEBABE12345678;
    var matches: u64 = 0;
    var checksum: u64 = 14695981039346656037;
    const hex = "0123456789abcdef";

    for (0..NUM_LINES) |idx_usize| {
        const idx: u64 = @intCast(idx_usize);
        const r0 = splitmix64(&rng);
        const r1 = splitmix64(&rng);
        for (0..LINE_LEN) |i| {
            line[i] = 'a' + @as(u8, @intCast((r0 +% @as(u64, i) * 7 +% idx) % 26));
        }

        var pos: usize = @intCast(r0 & 31);
        const kind: u32 = @intCast((r0 >> 8) & 7);
        if (kind < 5) {
            if ((kind & 1) == 0) {
                line[pos] = 'e';
                line[pos + 1] = 'r';
                line[pos + 2] = 'r';
                pos += 3;
            } else {
                line[pos] = 'w';
                line[pos + 1] = 'a';
                line[pos + 2] = 'r';
                line[pos + 3] = 'n';
                pos += 4;
            }
            line[pos] = '0' + @as(u8, @intCast(r1 % 10));
            line[pos + 1] = '0' + @as(u8, @intCast((r1 >> 4) % 10));
            line[pos + 2] = if (kind == 4) '_' else ':';
            line[pos + 3] = 's';
            line[pos + 4] = 'h';
            line[pos + 5] = 'd';
            pos += 6;
            if ((r1 & 3) == 0) {
                line[pos] = 'd';
                line[pos + 1] = 'x';
            } else if ((r1 & 3) == 1) {
                line[pos] = 'v';
                line[pos + 1] = 'k';
            } else {
                line[pos] = 'g';
                line[pos + 1] = 'l';
            }
            pos += 2;
            line[pos] = hex[@intCast((r1 >> 8) & 15)];
            line[pos + 1] = hex[@intCast((r1 >> 12) & 15)];
        }

        if (nfaMatch(&line, &visited, &gen)) {
            matches += 1;
            checksum = (checksum ^ idx) *% 1099511628211;
        }
    }

    var buf: [160]u8 = undefined;
    const out = try std.fmt.bufPrint(&buf, "RESULT={d}:{d}\n", .{ matches, checksum });
    try std.Io.File.stdout().writeStreamingAll(std.Io.Threaded.global_single_threaded.io(), out);
}
