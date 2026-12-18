const std = @import("std");

const Vec3 = struct {
    x: f64,
    y: f64,
    z: f64,
};

const Body = struct {
    pos: Vec3,
    vel: Vec3,
    mass: f64,
};

fn advance(bodies: []Body, dt: f64) void {
    const n = bodies.len;
    for (0..n) |i| {
        var bi = bodies[i];
        for (i + 1..n) |j| {
            var bj = bodies[j];
            const dx = bi.pos.x - bj.pos.x;
            const dy = bi.pos.y - bj.pos.y;
            const dz = bi.pos.z - bj.pos.z;
            const dist2 = dx * dx + dy * dy + dz * dz;
            const dist = @sqrt(dist2);
            const mag = dt / (dist2 * dist);
            const mj = bj.mass * mag;
            const mi = bi.mass * mag;
            bi.vel.x -= dx * mj;
            bi.vel.y -= dy * mj;
            bi.vel.z -= dz * mj;
            bj.vel.x += dx * mi;
            bj.vel.y += dy * mi;
            bj.vel.z += dz * mi;
            bodies[j] = bj;
        }
        bodies[i] = bi;
    }
    for (bodies) |*b| {
        b.pos.x += b.vel.x * dt;
        b.pos.y += b.vel.y * dt;
        b.pos.z += b.vel.z * dt;
    }
}

fn energy(bodies: []const Body) f64 {
    var e: f64 = 0.0;
    const n = bodies.len;
    for (0..n) |i| {
        const bi = bodies[i];
        e += 0.5 * bi.mass * (bi.vel.x * bi.vel.x + bi.vel.y * bi.vel.y + bi.vel.z * bi.vel.z);
        for (i + 1..n) |j| {
            const bj = bodies[j];
            const dx = bi.pos.x - bj.pos.x;
            const dy = bi.pos.y - bj.pos.y;
            const dz = bi.pos.z - bj.pos.z;
            e -= (bi.mass * bj.mass) / @sqrt(dx * dx + dy * dy + dz * dz);
        }
    }
    return e;
}

pub fn main() !void {
    const pi: f64 = 3.141592653589793;
    const solar: f64 = 4.0 * pi * pi;
    const days: f64 = 365.24;

    var bs = [5]Body{
        .{ .pos = .{ .x = 0.0, .y = 0.0, .z = 0.0 }, .vel = .{ .x = 0.0, .y = 0.0, .z = 0.0 }, .mass = solar },
        .{
            .pos = .{ .x = 4.8414314424647209, .y = -1.16032004402742839, .z = -0.103622044471123109 },
            .vel = .{ .x = 0.00166007664274403694 * days, .y = 0.00769901118419740425 * days, .z = -0.0000690460016972063023 * days },
            .mass = 0.000954791938424326609 * solar,
        },
        .{
            .pos = .{ .x = 8.34336671824457987, .y = 4.12479856412430479, .z = -0.403523417114321381 },
            .vel = .{ .x = -0.00276742510726862411 * days, .y = 0.00499852801234917238 * days, .z = 0.0000230417297573763929 * days },
            .mass = 0.000285885980666130812 * solar,
        },
        .{
            .pos = .{ .x = 12.894369562139131, .y = -15.1111514016986312, .z = -0.223307578892655734 },
            .vel = .{ .x = 0.00296460137564761618 * days, .y = 0.0023784717395948095 * days, .z = -0.0000296589568540237556 * days },
            .mass = 0.0000436624404335156298 * solar,
        },
        .{
            .pos = .{ .x = 15.3796971148509165, .y = -25.9193146099879641, .z = 0.179258772950371181 },
            .vel = .{ .x = 0.00268067772490389322 * days, .y = 0.00162824170038242295 * days, .z = -0.000095159225451971587 * days },
            .mass = 0.0000515138902046611451 * solar,
        },
    };

    var px: f64 = 0.0;
    var py: f64 = 0.0;
    var pz: f64 = 0.0;
    for (bs) |b| {
        px += b.vel.x * b.mass;
        py += b.vel.y * b.mass;
        pz += b.vel.z * b.mass;
    }
    bs[0].vel.x = -px / solar;
    bs[0].vel.y = -py / solar;
    bs[0].vel.z = -pz / solar;

    for (0..20_000_000) |_| {
        advance(&bs, 0.01);
    }

    const e = energy(&bs);
    const scaled: i64 = @intFromFloat(e * 1_000_000_000.0 + (if (e < 0.0) @as(f64, -0.5) else @as(f64, 0.5)));
    var buf: [128]u8 = undefined;
    const line = try std.fmt.bufPrint(&buf, "RESULT={d}\n", .{scaled});
    try std.Io.File.stdout().writeStreamingAll(std.Io.Threaded.global_single_threaded.io(), line);
}
