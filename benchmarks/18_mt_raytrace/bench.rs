const WIDTH: usize = 1024;
const HEIGHT: usize = 1024;
const AA: usize = 4;
const THREADS: usize = 16;

#[derive(Clone, Copy)]
struct Vec3 {
    x: f64,
    y: f64,
    z: f64,
}

#[derive(Clone, Copy)]
struct Sphere {
    center: Vec3,
    radius: f64,
    color: Vec3,
    refl: f64,
}

#[inline]
fn vadd(a: Vec3, b: Vec3) -> Vec3 { Vec3 { x: a.x + b.x, y: a.y + b.y, z: a.z + b.z } }
#[inline]
fn vsub(a: Vec3, b: Vec3) -> Vec3 { Vec3 { x: a.x - b.x, y: a.y - b.y, z: a.z - b.z } }
#[inline]
fn vmul(a: Vec3, s: f64) -> Vec3 { Vec3 { x: a.x * s, y: a.y * s, z: a.z * s } }
#[inline]
fn vdot(a: Vec3, b: Vec3) -> f64 { a.x * b.x + a.y * b.y + a.z * b.z }
#[inline]
fn vnorm(a: Vec3) -> Vec3 {
    let inv = 1.0 / vdot(a, a).sqrt();
    vmul(a, inv)
}

const SPHERES: [Sphere; 6] = [
    Sphere { center: Vec3 { x:  0.0, y:  0.0,  z: -4.5 }, radius: 1.0,  color: Vec3 { x: 0.90, y: 0.25, z: 0.20 }, refl: 0.35 },
    Sphere { center: Vec3 { x: -2.1, y: -0.2,  z: -5.2 }, radius: 0.8,  color: Vec3 { x: 0.20, y: 0.85, z: 0.30 }, refl: 0.25 },
    Sphere { center: Vec3 { x:  2.0, y:  0.1,  z: -5.0 }, radius: 0.9,  color: Vec3 { x: 0.20, y: 0.45, z: 0.95 }, refl: 0.45 },
    Sphere { center: Vec3 { x: -0.8, y:  1.2,  z: -6.2 }, radius: 0.7,  color: Vec3 { x: 0.95, y: 0.85, z: 0.20 }, refl: 0.30 },
    Sphere { center: Vec3 { x:  1.1, y: -0.4,  z: -3.2 }, radius: 0.45, color: Vec3 { x: 0.85, y: 0.30, z: 0.90 }, refl: 0.50 },
    Sphere { center: Vec3 { x: -1.2, y: -0.55, z: -3.4 }, radius: 0.35, color: Vec3 { x: 0.25, y: 0.90, z: 0.90 }, refl: 0.40 },
];

fn intersect_scene(ro: Vec3, rd: Vec3) -> Option<(f64, Vec3, Vec3, f64)> {
    let mut best_t = 1e30f64;
    let mut best_n = Vec3 { x: 0.0, y: 0.0, z: 0.0 };
    let mut best_col = Vec3 { x: 0.0, y: 0.0, z: 0.0 };
    let mut best_refl = 0.0f64;
    let mut hit = false;

    for sp in &SPHERES {
        let oc = vsub(ro, sp.center);
        let b = vdot(oc, rd);
        let c = vdot(oc, oc) - sp.radius * sp.radius;
        let disc = b * b - c;
        if disc > 0.0 {
            let s = disc.sqrt();
            let mut t = -b - s;
            if t < 1e-4 {
                t = -b + s;
            }
            if t > 1e-4 && t < best_t {
                best_t = t;
                let p = vadd(ro, vmul(rd, t));
                best_n = vmul(vsub(p, sp.center), 1.0 / sp.radius);
                best_col = sp.color;
                best_refl = sp.refl;
                hit = true;
            }
        }
    }

    if rd.y < -1e-6 || rd.y > 1e-6 {
        let t = (-1.0 - ro.y) / rd.y;
        if t > 1e-4 && t < best_t {
            best_t = t;
            let p = vadd(ro, vmul(rd, t));
            let cx = (p.x * 1.5).floor() as i32;
            let cz = (p.z * 1.5).floor() as i32;
            let chk = (cx + cz) & 1;
            best_n = Vec3 { x: 0.0, y: 1.0, z: 0.0 };
            best_col = if chk != 0 {
                Vec3 { x: 0.85, y: 0.85, z: 0.85 }
            } else {
                Vec3 { x: 0.20, y: 0.22, z: 0.26 }
            };
            best_refl = 0.20;
            hit = true;
        }
    }

    if hit {
        Some((best_t, best_n, best_col, best_refl))
    } else {
        None
    }
}

fn in_shadow(p: Vec3, ldir: Vec3, max_d: f64) -> bool {
    for sp in &SPHERES {
        let oc = vsub(p, sp.center);
        let b = vdot(oc, ldir);
        let c = vdot(oc, oc) - sp.radius * sp.radius;
        let disc = b * b - c;
        if disc > 0.0 {
            let s = disc.sqrt();
            let t = -b - s;
            if t > 1e-4 && t < max_d {
                return true;
            }
        }
    }
    false
}

fn trace_ray(mut ro: Vec3, mut rd: Vec3) -> Vec3 {
    let light_pos = Vec3 { x: 4.0, y: 6.0, z: -1.0 };
    let mut accum = Vec3 { x: 0.0, y: 0.0, z: 0.0 };
    let mut weight = 1.0f64;

    for _ in 0..4 {
        let Some((t, n, col, refl)) = intersect_scene(ro, rd) else {
            let sky = 0.5 * (rd.y + 1.0);
            let bg = Vec3 {
                x: 0.15 + 0.35 * sky,
                y: 0.25 + 0.45 * sky,
                z: 0.45 + 0.50 * sky,
            };
            accum = vadd(accum, vmul(bg, weight));
            break;
        };

        let p = vadd(ro, vmul(rd, t));
        let to_l = vsub(light_pos, p);
        let ldist = vdot(to_l, to_l).sqrt();
        let ldir = vmul(to_l, 1.0 / ldist);

        let mut diff = 0.0f64;
        let mut spec = 0.0f64;
        if !in_shadow(vadd(p, vmul(n, 1e-4)), ldir, ldist) {
            let ndl = vdot(n, ldir);
            if ndl > 0.0 {
                diff = ndl;
                let hvec = vnorm(vsub(ldir, rd));
                let ndh = vdot(n, hvec);
                if ndh > 0.0 {
                    let p2 = ndh * ndh;
                    let p4 = p2 * p2;
                    let p8 = p4 * p4;
                    let p16 = p8 * p8;
                    spec = p16 * p16 * 0.6;
                }
            }
        }

        let shade = 0.14 + 0.86 * diff;
        let local_c = Vec3 {
            x: col.x * shade + spec,
            y: col.y * shade + spec,
            z: col.z * shade + spec,
        };
        accum = vadd(accum, vmul(local_c, weight * (1.0 - refl)));
        weight *= refl;
        if weight < 0.01 {
            break;
        }

        let rdn = vdot(rd, n);
        rd = vnorm(vsub(rd, vmul(n, 2.0 * rdn)));
        ro = vadd(p, vmul(n, 1e-4));
    }
    accum
}

fn render_stripe(tid: usize) -> Vec<(usize, f64, f64, f64)> {
    let cam = Vec3 { x: 0.0, y: 0.35, z: 1.2 };
    let inv_aa = 1.0f64 / ((AA * AA) as f64);
    let mut out = Vec::with_capacity(HEIGHT / THREADS + 1);
    let mut y = tid;
    while y < HEIGHT {
        let mut rr = 0.0f64;
        let mut rg = 0.0f64;
        let mut rb = 0.0f64;
        for x in 0..WIDTH {
            let mut pr = 0.0f64;
            let mut pg = 0.0f64;
            let mut pb = 0.0f64;
            for sy in 0..AA {
                let v = 1.0 - 2.0 * ((y as f64) + ((sy as f64) + 0.5) / (AA as f64)) / (HEIGHT as f64);
                for sx in 0..AA {
                    let u = 2.0 * ((x as f64) + ((sx as f64) + 0.5) / (AA as f64)) / (WIDTH as f64) - 1.0;
                    let rd = vnorm(Vec3 { x: u, y: v, z: -1.6 });
                    let c = trace_ray(cam, rd);
                    pr += c.x.clamp(0.0, 1.0);
                    pg += c.y.clamp(0.0, 1.0);
                    pb += c.z.clamp(0.0, 1.0);
                }
            }
            rr += pr * inv_aa;
            rg += pg * inv_aa;
            rb += pb * inv_aa;
        }
        out.push((y, rr, rg, rb));
        y += THREADS;
    }
    out
}

fn main() {
    let mut row_r = vec![0.0f64; HEIGHT];
    let mut row_g = vec![0.0f64; HEIGHT];
    let mut row_b = vec![0.0f64; HEIGHT];

    std::thread::scope(|s| {
        let handles: Vec<_> = (0..THREADS)
            .map(|tid| s.spawn(move || render_stripe(tid)))
            .collect();
        for h in handles {
            for (y, rr, rg, rb) in h.join().unwrap() {
                row_r[y] = rr;
                row_g[y] = rg;
                row_b[y] = rb;
            }
        }
    });

    let mut sum_r = 0.0f64;
    let mut sum_g = 0.0f64;
    let mut sum_b = 0.0f64;
    for y in 0..HEIGHT {
        sum_r += row_r[y];
        sum_g += row_g[y];
        sum_b += row_b[y];
    }

    let qr = (sum_r * 100.0 + 0.5) as i64;
    let qg = (sum_g * 100.0 + 0.5) as i64;
    let qb = (sum_b * 100.0 + 0.5) as i64;
    println!("RESULT={}:{}:{}", qr, qg, qb);
}
