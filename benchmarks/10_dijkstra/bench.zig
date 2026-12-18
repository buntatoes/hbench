const std = @import("std");

const NUM_NODES: usize = 200_000;
const DEG: usize = 6;
const NUM_EDGES: usize = NUM_NODES * DEG;
const INF_DIST: u64 = 0x3fffffffffffffff;

inline fn splitmix64(state: *u64) u64 {
    state.* +%= 0x9e3779b97f4a7c15;
    var z = state.*;
    z = (z ^ (z >> 30)) *% 0xbf58476d1ce4e5b9;
    z = (z ^ (z >> 27)) *% 0x94d049bb133111eb;
    return z ^ (z >> 31);
}

const HeapItem = struct {
    dist: u64,
    node: u32,
};

const MinHeap = struct {
    alloc: std.mem.Allocator,
    buf: []HeapItem,
    len: usize,

    fn init(alloc: std.mem.Allocator) !MinHeap {
        return .{
            .alloc = alloc,
            .buf = try alloc.alloc(HeapItem, 1024),
            .len = 0,
        };
    }

    fn deinit(self: *MinHeap) void {
        self.alloc.free(self.buf);
    }

    fn push(self: *MinHeap, dist: u64, node: u32) !void {
        if (self.len == self.buf.len) {
            self.buf = try self.alloc.realloc(self.buf, self.buf.len * 2);
        }
        var i = self.len;
        self.len += 1;
        const h = self.buf;
        while (i > 0) {
            const p = (i - 1) >> 1;
            if (h[p].dist <= dist) break;
            h[i] = h[p];
            i = p;
        }
        h[i] = .{ .dist = dist, .node = node };
    }

    fn pop(self: *MinHeap) HeapItem {
        const h = self.buf;
        const top = h[0];
        self.len -= 1;
        const n = self.len;
        if (n > 0) {
            const last = h[n];
            var i: usize = 0;
            while (true) {
                const l = (i << 1) + 1;
                if (l >= n) break;
                const r = l + 1;
                const c = if (r < n and h[r].dist < h[l].dist) r else l;
                if (last.dist <= h[c].dist) break;
                h[i] = h[c];
                i = c;
            }
            h[i] = last;
        }
        return top;
    }
};

pub fn main() !void {
    const alloc = std.heap.smp_allocator;
    const to = try alloc.alloc(u32, NUM_EDGES);
    defer alloc.free(to);
    const wt = try alloc.alloc(u32, NUM_EDGES);
    defer alloc.free(wt);
    const dist = try alloc.alloc(u64, NUM_NODES);
    defer alloc.free(dist);

    var rng: u64 = 0x123456789abcdef0;
    for (0..NUM_NODES) |u| {
        const base = u * DEG;
        to[base] = if (u + 1 < NUM_NODES) @intCast(u + 1) else 0;
        wt[base] = @intCast((splitmix64(&rng) % 997) + 1);
        for (1..DEG) |k| {
            const r1 = splitmix64(&rng);
            const r2 = splitmix64(&rng);
            to[base + k] = @intCast(r1 % NUM_NODES);
            wt[base + k] = @intCast((r2 % 997) + 1);
        }
    }

    var heap = try MinHeap.init(alloc);
    defer heap.deinit();

    var checksum: u64 = 0;
    var max_dist: u64 = 0;

    for (0..3) |src_usize| {
        const src: u32 = @intCast(src_usize);
        @memset(dist, INF_DIST);
        heap.len = 0;
        dist[src] = 0;
        try heap.push(0, src);

        while (heap.len > 0) {
            const cur = heap.pop();
            if (cur.dist > dist[cur.node]) continue;
            const base = @as(usize, cur.node) * DEG;
            for (0..DEG) |k| {
                const v = to[base + k];
                const nd = cur.dist + @as(u64, wt[base + k]);
                if (nd < dist[v]) {
                    dist[v] = nd;
                    try heap.push(nd, v);
                }
            }
        }

        for (dist) |d| {
            checksum +%= d;
            if (d > max_dist) max_dist = d;
        }
    }

    var buf: [160]u8 = undefined;
    const line = try std.fmt.bufPrint(&buf, "RESULT={d} {d}\n", .{ checksum, max_dist });
    try std.Io.File.stdout().writeStreamingAll(std.Io.Threaded.global_single_threaded.io(), line);
}
