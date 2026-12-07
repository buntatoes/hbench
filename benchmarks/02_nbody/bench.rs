#[derive(Clone, Copy)]
struct Vec3 {
    x: f64,
    y: f64,
    z: f64,
}

#[derive(Clone, Copy)]
struct Body {
    pos: Vec3,
    vel: Vec3,
    mass: f64,
}

fn advance(bodies: &mut [Body; 5], dt: f64) {
    for i in 0..5 {
        let mut bi = bodies[i];
        for j in (i + 1)..5 {
            let mut bj = bodies[j];
            let dx = bi.pos.x - bj.pos.x;
            let dy = bi.pos.y - bj.pos.y;
            let dz = bi.pos.z - bj.pos.z;
            let dist2 = dx * dx + dy * dy + dz * dz;
            let dist = dist2.sqrt();
            let mag = dt / (dist2 * dist);
            let mj = bj.mass * mag;
            let mi = bi.mass * mag;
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
    for b in bodies.iter_mut() {
        b.pos.x += b.vel.x * dt;
        b.pos.y += b.vel.y * dt;
        b.pos.z += b.vel.z * dt;
    }
}

fn energy(bodies: &[Body; 5]) -> f64 {
    let mut e = 0.0;
    for i in 0..5 {
        let bi = bodies[i];
        e += 0.5 * bi.mass * (bi.vel.x * bi.vel.x + bi.vel.y * bi.vel.y + bi.vel.z * bi.vel.z);
        for j in (i + 1)..5 {
            let bj = bodies[j];
            let dx = bi.pos.x - bj.pos.x;
            let dy = bi.pos.y - bj.pos.y;
            let dz = bi.pos.z - bj.pos.z;
            e -= (bi.mass * bj.mass) / (dx * dx + dy * dy + dz * dz).sqrt();
        }
    }
    e
}

fn main() {
    let pi: f64 = 3.141592653589793;
    let solar: f64 = 4.0 * pi * pi;
    let days: f64 = 365.24;

    let mut bs = [
        Body {
            pos: Vec3 { x: 0.0, y: 0.0, z: 0.0 },
            vel: Vec3 { x: 0.0, y: 0.0, z: 0.0 },
            mass: solar,
        },
        Body {
            pos: Vec3 { x: 4.8414314424647209, y: -1.16032004402742839, z: -0.103622044471123109 },
            vel: Vec3 { x: 0.00166007664274403694 * days, y: 0.00769901118419740425 * days, z: -0.0000690460016972063023 * days },
            mass: 0.000954791938424326609 * solar,
        },
        Body {
            pos: Vec3 { x: 8.34336671824457987, y: 4.12479856412430479, z: -0.403523417114321381 },
            vel: Vec3 { x: -0.00276742510726862411 * days, y: 0.00499852801234917238 * days, z: 0.0000230417297573763929 * days },
            mass: 0.000285885980666130812 * solar,
        },
        Body {
            pos: Vec3 { x: 12.894369562139131, y: -15.1111514016986312, z: -0.223307578892655734 },
            vel: Vec3 { x: 0.00296460137564761618 * days, y: 0.0023784717395948095 * days, z: -0.0000296589568540237556 * days },
            mass: 0.0000436624404335156298 * solar,
        },
        Body {
            pos: Vec3 { x: 15.3796971148509165, y: -25.9193146099879641, z: 0.179258772950371181 },
            vel: Vec3 { x: 0.00268067772490389322 * days, y: 0.00162824170038242295 * days, z: -0.000095159225451971587 * days },
            mass: 0.0000515138902046611451 * solar,
        },
    ];

    let (mut px, mut py, mut pz) = (0.0, 0.0, 0.0);
    for b in &bs {
        px += b.vel.x * b.mass;
        py += b.vel.y * b.mass;
        pz += b.vel.z * b.mass;
    }
    bs[0].vel.x = -px / solar;
    bs[0].vel.y = -py / solar;
    bs[0].vel.z = -pz / solar;

    for _ in 0..20_000_000u64 {
        advance(&mut bs, 0.01);
    }

    let e = energy(&bs);
    let scaled = (e * 1_000_000_000.0 + if e < 0.0 { -0.5 } else { 0.5 }) as i64;
    println!("RESULT={}", scaled);
}
