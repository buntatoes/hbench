const std = @import("std");

const WIDTH: usize = 1024;
const HEIGHT: usize = 1024;
const AA: usize = 4;
const THREADS: usize = 16;

const Vec3 = struct {
    x: f64,
    y: f64,
    z: f64,
};

const Sphere = struct {
    center: Vec3,
    radius: f64,
    color: Vec3,
    refl: f64,
};

const Hit = struct {
    t: f64,
    n: Vec3,
    col: Vec3,
    refl: f64,
};

inline fn vadd(a: Vec3, b: Vec3) Vec3 {
    return .{ .x = a.x + b.x, .y = a.y + b.y, .z = a.z + b.z };
}

inline fn vsub(a: Vec3, b: Vec3) Vec3 {
    return .{ .x = a.x - b.x, .y = a.y - b.y, .z = a.z - b.z };
}

inline fn vmul(a: Vec3, s: f64) Vec3 {
    return .{ .x = a.x * s, .y = a.y * s, .z = a.z * s };
}

inline fn vdot(a: Vec3, b: Vec3) f64 {
    return a.x * b.x + a.y * b.y + a.z * b.z;
}

inline fn vnorm(a: Vec3) Vec3 {
    return vmul(a, 1.0 / @sqrt(vdot(a, a)));
}

const SPHERES = [6]Sphere{
    .{ .center = .{ .x = 0.0, .y = 0.0, .z = -4.5 }, .radius = 1.0, .color = .{ .x = 0.90, .y = 0.25, .z = 0.20 }, .refl = 0.35 },
    .{ .center = .{ .x = -2.1, .y = -0.2, .z = -5.2 }, .radius = 0.8, .color = .{ .x = 0.20, .y = 0.85, .z = 0.30 }, .refl = 0.25 },
    .{ .center = .{ .x = 2.0, .y = 0.1, .z = -5.0 }, .radius = 0.9, .color = .{ .x = 0.20, .y = 0.45, .z = 0.95 }, .refl = 0.45 },
    .{ .center = .{ .x = -0.8, .y = 1.2, .z = -6.2 }, .radius = 0.7, .color = .{ .x = 0.95, .y = 0.85, .z = 0.20 }, .refl = 0.30 },
    .{ .center = .{ .x = 1.1, .y = -0.4, .z = -3.2 }, .radius = 0.45, .color = .{ .x = 0.85, .y = 0.30, .z = 0.90 }, .refl = 0.50 },
    .{ .center = .{ .x = -1.2, .y = -0.55, .z = -3.4 }, .radius = 0.35, .color = .{ .x = 0.25, .y = 0.90, .z = 0.90 }, .refl = 0.40 },
};

fn intersectScene(ro: Vec3, rd: Vec3) ?Hit {
    var best_t: f64 = 1e30;
    var best: ?Hit = null;

    for (SPHERES) |sp| {
        const oc = vsub(ro, sp.center);
        const b = vdot(oc, rd);
        const c = vdot(oc, oc) - sp.radius * sp.radius;
        const disc = b * b - c;
        if (disc > 0.0) {
            const s = @sqrt(disc);
            var t = -b - s;
            if (t < 1e-4) t = -b + s;
            if (t > 1e-4 and t < best_t) {
                best_t = t;
                const p = vadd(ro, vmul(rd, t));
                best = .{
                    .t = t,
                    .n = vmul(vsub(p, sp.center), 1.0 / sp.radius),
                    .col = sp.color,
                    .refl = sp.refl,
                };
            }
        }
    }

    if (rd.y < -1e-6 or rd.y > 1e-6) {
        const t = (-1.0 - ro.y) / rd.y;
        if (t > 1e-4 and t < best_t) {
            best_t = t;
            const p = vadd(ro, vmul(rd, t));
            const cx: i32 = @intFromFloat(@floor(p.x * 1.5));
            const cz: i32 = @intFromFloat(@floor(p.z * 1.5));
            const chk = ((cx +% cz) & 1) != 0;
            best = .{
                .t = t,
                .n = .{ .x = 0.0, .y = 1.0, .z = 0.0 },
                .col = if (chk) Vec3{ .x = 0.85, .y = 0.85, .z = 0.85 } else Vec3{ .x = 0.20, .y = 0.22, .z = 0.26 },
                .refl = 0.20,
            };
        }
    }

    return best;
}

fn inShadow(p: Vec3, ldir: Vec3, max_d: f64) bool {
    for (SPHERES) |sp| {
        const oc = vsub(p, sp.center);
        const b = vdot(oc, ldir);
        const c = vdot(oc, oc) - sp.radius * sp.radius;
        const disc = b * b - c;
        if (disc > 0.0) {
            const s = @sqrt(disc);
            const t = -b - s;
            if (t > 1e-4 and t < max_d) return true;
        }
    }
    return false;
}

fn traceRay(ro_in: Vec3, rd_in: Vec3) Vec3 {
    const light_pos = Vec3{ .x = 4.0, .y = 6.0, .z = -1.0 };
    var ro = ro_in;
    var rd = rd_in;
    var accum = Vec3{ .x = 0.0, .y = 0.0, .z = 0.0 };
    var weight: f64 = 1.0;

    for (0..4) |_| {
        const hit = intersectScene(ro, rd) orelse {
            const sky = 0.5 * (rd.y + 1.0);
            const bg = Vec3{ .x = 0.15 + 0.35 * sky, .y = 0.25 + 0.45 * sky, .z = 0.45 + 0.50 * sky };
            accum = vadd(accum, vmul(bg, weight));
            break;
        };

        const p = vadd(ro, vmul(rd, hit.t));
        const to_l = vsub(light_pos, p);
        const ldist = @sqrt(vdot(to_l, to_l));
        const ldir = vmul(to_l, 1.0 / ldist);

        var diff: f64 = 0.0;
        var spec: f64 = 0.0;
        if (!inShadow(vadd(p, vmul(hit.n, 1e-4)), ldir, ldist)) {
            const ndl = vdot(hit.n, ldir);
            if (ndl > 0.0) {
                diff = ndl;
                const hvec = vnorm(vsub(ldir, rd));
                const ndh = vdot(hit.n, hvec);
                if (ndh > 0.0) {
                    const p2 = ndh * ndh;
                    const p4 = p2 * p2;
                    const p8 = p4 * p4;
                    const p16 = p8 * p8;
                    spec = p16 * p16 * 0.6;
                }
            }
        }

        const shade = 0.14 + 0.86 * diff;
        const local_c = Vec3{
            .x = hit.col.x * shade + spec,
            .y = hit.col.y * shade + spec,
            .z = hit.col.z * shade + spec,
        };
        accum = vadd(accum, vmul(local_c, weight * (1.0 - hit.refl)));
        weight *= hit.refl;
        if (weight < 0.01) break;

        const rdn = vdot(rd, hit.n);
        rd = vnorm(vsub(rd, vmul(hit.n, 2.0 * rdn)));
        ro = vadd(p, vmul(hit.n, 1e-4));
    }
    return accum;
}

const WorkerArgs = struct {
    tid: usize,
    row_r: []f64,
    row_g: []f64,
    row_b: []f64,
};

fn worker(w: *const WorkerArgs) void {
    const cam = Vec3{ .x = 0.0, .y = 0.35, .z = 1.2 };
    const inv_aa: f64 = 1.0 / @as(f64, @floatFromInt(AA * AA));
    const aa_f: f64 = @floatFromInt(AA);
    const w_f: f64 = @floatFromInt(WIDTH);
    const h_f: f64 = @floatFromInt(HEIGHT);

    var y: usize = w.tid;
    while (y < HEIGHT) : (y += THREADS) {
        var rr: f64 = 0.0;
        var rg: f64 = 0.0;
        var rb: f64 = 0.0;
        const y_f: f64 = @floatFromInt(y);
        for (0..WIDTH) |x| {
            const x_f: f64 = @floatFromInt(x);
            var pr: f64 = 0.0;
            var pg: f64 = 0.0;
            var pb: f64 = 0.0;
            for (0..AA) |sy| {
                const v = 1.0 - 2.0 * (y_f + (@as(f64, @floatFromInt(sy)) + 0.5) / aa_f) / h_f;
                for (0..AA) |sx| {
                    const u = 2.0 * (x_f + (@as(f64, @floatFromInt(sx)) + 0.5) / aa_f) / w_f - 1.0;
                    const rd = vnorm(.{ .x = u, .y = v, .z = -1.6 });
                    const c = traceRay(cam, rd);
                    pr += @min(@as(f64, 1.0), @max(@as(f64, 0.0), c.x));
                    pg += @min(@as(f64, 1.0), @max(@as(f64, 0.0), c.y));
                    pb += @min(@as(f64, 1.0), @max(@as(f64, 0.0), c.z));
                }
            }
            rr += pr * inv_aa;
            rg += pg * inv_aa;
            rb += pb * inv_aa;
        }
        w.row_r[y] = rr;
        w.row_g[y] = rg;
        w.row_b[y] = rb;
    }
}

pub fn main() !void {
    const alloc = std.heap.smp_allocator;
    const rr = try alloc.alloc(f64, HEIGHT);
    defer alloc.free(rr);
    const rg = try alloc.alloc(f64, HEIGHT);
    defer alloc.free(rg);
    const rb = try alloc.alloc(f64, HEIGHT);
    defer alloc.free(rb);

    var threads: [THREADS]std.Thread = undefined;
    var args: [THREADS]WorkerArgs = undefined;
    for (0..THREADS) |t| {
        args[t] = .{ .tid = t, .row_r = rr, .row_g = rg, .row_b = rb };
        threads[t] = try std.Thread.spawn(.{}, worker, .{&args[t]});
    }
    for (0..THREADS) |t| {
        threads[t].join();
    }

    var sum_r: f64 = 0.0;
    var sum_g: f64 = 0.0;
    var sum_b: f64 = 0.0;
    for (0..HEIGHT) |y| {
        sum_r += rr[y];
        sum_g += rg[y];
        sum_b += rb[y];
    }

    const qr: i64 = @intFromFloat(sum_r * 100.0 + 0.5);
    const qg: i64 = @intFromFloat(sum_g * 100.0 + 0.5);
    const qb: i64 = @intFromFloat(sum_b * 100.0 + 0.5);
    var buf: [160]u8 = undefined;
    const line = try std.fmt.bufPrint(&buf, "RESULT={d}:{d}:{d}\n", .{ qr, qg, qb });
    try std.Io.File.stdout().writeStreamingAll(std.Io.Threaded.global_single_threaded.io(), line);
}
