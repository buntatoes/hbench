const std = @import("std");

inline fn mix64(x_in: u64) u64 {
    var x = x_in +% 0x9E3779B97F4A7C15;
    x = (x ^ (x >> 30)) *% 0xBF58476D1CE4E5B9;
    x = (x ^ (x >> 27)) *% 0x94D049BB133111EB;
    return x ^ (x >> 31);
}

const HashMap = struct {
    alloc: std.mem.Allocator,
    keys: []u64,
    vals: []u64,
    states: []u8,
    cap: usize,
    count: usize,
    used: usize,

    fn init(alloc: std.mem.Allocator, cap: usize) !HashMap {
        const keys = try alloc.alloc(u64, cap);
        const vals = try alloc.alloc(u64, cap);
        const states = try alloc.alloc(u8, cap);
        @memset(states, 0);
        return .{
            .alloc = alloc,
            .keys = keys,
            .vals = vals,
            .states = states,
            .cap = cap,
            .count = 0,
            .used = 0,
        };
    }

    fn deinit(self: *HashMap) void {
        self.alloc.free(self.keys);
        self.alloc.free(self.vals);
        self.alloc.free(self.states);
    }

    fn rehash(self: *HashMap, new_cap: usize) std.mem.Allocator.Error!void {
        const ok = self.keys;
        const ov = self.vals;
        const os = self.states;
        const ocap = self.cap;

        self.keys = try self.alloc.alloc(u64, new_cap);
        self.vals = try self.alloc.alloc(u64, new_cap);
        self.states = try self.alloc.alloc(u8, new_cap);
        @memset(self.states, 0);
        self.cap = new_cap;
        self.count = 0;
        self.used = 0;

        for (0..ocap) |i| {
            if (os[i] == 1) {
                try self.put(ok[i], ov[i]);
            }
        }
        self.alloc.free(ok);
        self.alloc.free(ov);
        self.alloc.free(os);
    }

    fn put(self: *HashMap, key: u64, val: u64) std.mem.Allocator.Error!void {
        if ((self.used + 1) * 10 >= self.cap * 7) {
            const next_cap = if (self.count * 2 < self.cap) self.cap else self.cap * 2;
            try self.rehash(next_cap);
        }
        const mask = self.cap - 1;
        var idx: usize = @truncate(mix64(key) & mask);
        var first_tomb: ?usize = null;
        while (true) {
            const st = self.states[idx];
            if (st == 0) {
                const target = first_tomb orelse idx;
                if (first_tomb == null) self.used += 1;
                self.keys[target] = key;
                self.vals[target] = val;
                self.states[target] = 1;
                self.count += 1;
                return;
            }
            if (st == 1 and self.keys[idx] == key) {
                self.vals[idx] = val;
                return;
            }
            if (st == 2 and first_tomb == null) {
                first_tomb = idx;
            }
            idx = (idx + 1) & mask;
        }
    }

    fn get(self: *const HashMap, key: u64) ?u64 {
        const mask = self.cap - 1;
        var idx: usize = @truncate(mix64(key) & mask);
        while (true) {
            const st = self.states[idx];
            if (st == 0) return null;
            if (st == 1 and self.keys[idx] == key) {
                return self.vals[idx];
            }
            idx = (idx + 1) & mask;
        }
    }

    fn del(self: *HashMap, key: u64) bool {
        const mask = self.cap - 1;
        var idx: usize = @truncate(mix64(key) & mask);
        while (true) {
            const st = self.states[idx];
            if (st == 0) return false;
            if (st == 1 and self.keys[idx] == key) {
                self.states[idx] = 2;
                self.count -= 1;
                return true;
            }
            idx = (idx + 1) & mask;
        }
    }
};

pub fn main() !void {
    var m = try HashMap.init(std.heap.smp_allocator, 16);
    defer m.deinit();

    var i: u64 = 0;
    while (i < 1_500_000) : (i += 1) {
        try m.put(mix64(i + 1), i * 3 + 7);
    }
    i = 0;
    while (i < 500_000) : (i += 1) {
        _ = m.del(mix64(i + 1));
    }
    i = 1_500_000;
    while (i < 2_000_000) : (i += 1) {
        try m.put(mix64(i + 1), i * 3 + 7);
    }

    var found: u64 = 0;
    var vsum: u64 = 0;
    i = 0;
    while (i < 2_000_000) : (i += 1) {
        if (m.get(mix64(i + 1))) |v| {
            found += 1;
            vsum +%= v;
        }
    }

    var buf: [160]u8 = undefined;
    const line = try std.fmt.bufPrint(&buf, "RESULT={d}:{d}:{d}\n", .{ m.count, found, vsum });
    try std.Io.File.stdout().writeStreamingAll(std.Io.Threaded.global_single_threaded.io(), line);
}
