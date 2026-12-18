const std = @import("std");

fn insertionSort(a: []u64, lo: usize, hi: usize) void {
    var i: usize = lo + 1;
    while (i <= hi) : (i += 1) {
        const key = a[i];
        var j = i;
        while (j > lo and a[j - 1] > key) {
            a[j] = a[j - 1];
            j -= 1;
        }
        a[j] = key;
    }
}

fn quicksort(a: []u64) void {
    const n = a.len;
    if (n <= 1) return;
    var stack_lo: [128]usize = undefined;
    var stack_hi: [128]usize = undefined;
    var sp: usize = 0;
    stack_lo[sp] = 0;
    stack_hi[sp] = n - 1;
    sp += 1;

    while (sp > 0) {
        sp -= 1;
        var lo = stack_lo[sp];
        var hi = stack_hi[sp];

        while (hi > lo) {
            if (hi - lo <= 16) {
                insertionSort(a, lo, hi);
                break;
            }
            const mid = lo + ((hi - lo) >> 1);
            if (a[mid] < a[lo]) std.mem.swap(u64, &a[lo], &a[mid]);
            if (a[hi] < a[lo]) std.mem.swap(u64, &a[lo], &a[hi]);
            if (a[hi] < a[mid]) std.mem.swap(u64, &a[mid], &a[hi]);
            const pivot = a[mid];

            var i = lo;
            var j = hi;
            while (true) {
                while (a[i] < pivot) i += 1;
                while (a[j] > pivot) j -= 1;
                if (i >= j) break;
                std.mem.swap(u64, &a[i], &a[j]);
                i += 1;
                j -= 1;
            }

            if (j - lo < hi - (j + 1)) {
                if (j + 1 < hi) {
                    stack_lo[sp] = j + 1;
                    stack_hi[sp] = hi;
                    sp += 1;
                }
                hi = j;
            } else {
                if (lo < j) {
                    stack_lo[sp] = lo;
                    stack_hi[sp] = j;
                    sp += 1;
                }
                lo = j + 1;
            }
        }
    }
}

pub fn main() !void {
    const alloc = std.heap.smp_allocator;
    const n: usize = 2_000_000;
    const a = try alloc.alloc(u64, n);
    defer alloc.free(a);

    var s: u64 = 0x123456789ABCDEF0;
    for (a) |*slot| {
        s +%= 0x9E3779B97F4A7C15;
        var z = s;
        z = (z ^ (z >> 30)) *% 0xBF58476D1CE4E5B9;
        z = (z ^ (z >> 27)) *% 0x94D049BB133111EB;
        slot.* = z ^ (z >> 31);
    }

    quicksort(a);

    var ok: u32 = 1;
    for (1..n) |i| {
        if (a[i - 1] > a[i]) {
            ok = 0;
            break;
        }
    }

    var buf: [160]u8 = undefined;
    const line = try std.fmt.bufPrint(&buf, "RESULT={d}:{d}:{d}:{d}\n", .{ ok, a[0], a[n >> 1], a[n - 1] });
    try std.Io.File.stdout().writeStreamingAll(std.Io.Threaded.global_single_threaded.io(), line);
}
