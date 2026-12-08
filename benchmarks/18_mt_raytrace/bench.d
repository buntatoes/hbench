import core.stdc.math : floor, sqrt;
import core.stdc.stdio : printf;
import core.stdc.stdlib : malloc, free, abort;
import core.thread : Thread;

enum int WIDTH = 1024;
enum int HEIGHT = 1024;
enum int AA = 4;
enum int THREADS = 16;

struct Vec3 {
    double x, y, z;
}

struct Sphere {
    Vec3 center;
    double radius;
    Vec3 color;
    double refl;
}

Vec3 vadd(Vec3 a, Vec3 b) @nogc nothrow { return Vec3(a.x + b.x, a.y + b.y, a.z + b.z); }
Vec3 vsub(Vec3 a, Vec3 b) @nogc nothrow { return Vec3(a.x - b.x, a.y - b.y, a.z - b.z); }
Vec3 vmul(Vec3 a, double s) @nogc nothrow { return Vec3(a.x * s, a.y * s, a.z * s); }
double vdot(Vec3 a, Vec3 b) @nogc nothrow { return a.x * b.x + a.y * b.y + a.z * b.z; }
Vec3 vnorm(Vec3 a) @nogc nothrow {
    double inv = 1.0 / sqrt(vdot(a, a));
    return vmul(a, inv);
}

immutable Sphere[6] SPHERES = [
    Sphere(Vec3( 0.0,  0.0, -4.5), 1.0,  Vec3(0.90, 0.25, 0.20), 0.35),
    Sphere(Vec3(-2.1, -0.2, -5.2), 0.8,  Vec3(0.20, 0.85, 0.30), 0.25),
    Sphere(Vec3( 2.0,  0.1, -5.0), 0.9,  Vec3(0.20, 0.45, 0.95), 0.45),
    Sphere(Vec3(-0.8,  1.2, -6.2), 0.7,  Vec3(0.95, 0.85, 0.20), 0.30),
    Sphere(Vec3( 1.1, -0.4, -3.2), 0.45, Vec3(0.85, 0.30, 0.90), 0.50),
    Sphere(Vec3(-1.2, -0.55, -3.4), 0.35, Vec3(0.25, 0.90, 0.90), 0.40),
];

bool intersectScene(Vec3 ro, Vec3 rd, out double out_t, out Vec3 out_n, out Vec3 out_col, out double out_refl) @nogc nothrow {
    double best_t = 1e30;
    bool hit = false;
    out_n = Vec3(0, 0, 0);
    out_col = Vec3(0, 0, 0);
    out_refl = 0.0;

    foreach (i; 0 .. 6) {
        Vec3 oc = vsub(ro, SPHERES[i].center);
        double b = vdot(oc, rd);
        double c = vdot(oc, oc) - SPHERES[i].radius * SPHERES[i].radius;
        double disc = b * b - c;
        if (disc > 0.0) {
            double s = sqrt(disc);
            double t = -b - s;
            if (t < 1e-4) t = -b + s;
            if (t > 1e-4 && t < best_t) {
                best_t = t;
                Vec3 p = vadd(ro, vmul(rd, t));
                out_n = vmul(vsub(p, SPHERES[i].center), 1.0 / SPHERES[i].radius);
                out_col = SPHERES[i].color;
                out_refl = SPHERES[i].refl;
                hit = true;
            }
        }
    }

    if (rd.y < -1e-6 || rd.y > 1e-6) {
        double t = (-1.0 - ro.y) / rd.y;
        if (t > 1e-4 && t < best_t) {
            best_t = t;
            Vec3 p = vadd(ro, vmul(rd, t));
            int cx = cast(int)floor(p.x * 1.5);
            int cz = cast(int)floor(p.z * 1.5);
            int chk = (cx + cz) & 1;
            out_n = Vec3(0.0, 1.0, 0.0);
            out_col = chk != 0 ? Vec3(0.85, 0.85, 0.85) : Vec3(0.20, 0.22, 0.26);
            out_refl = 0.20;
            hit = true;
        }
    }

    out_t = best_t;
    return hit;
}

bool inShadow(Vec3 p, Vec3 ldir, double max_d) @nogc nothrow {
    foreach (i; 0 .. 6) {
        Vec3 oc = vsub(p, SPHERES[i].center);
        double b = vdot(oc, ldir);
        double c = vdot(oc, oc) - SPHERES[i].radius * SPHERES[i].radius;
        double disc = b * b - c;
        if (disc > 0.0) {
            double s = sqrt(disc);
            double t = -b - s;
            if (t > 1e-4 && t < max_d) return true;
        }
    }
    return false;
}

Vec3 traceRay(Vec3 ro, Vec3 rd) @nogc nothrow {
    Vec3 light_pos = Vec3(4.0, 6.0, -1.0);
    Vec3 accum = Vec3(0.0, 0.0, 0.0);
    double weight = 1.0;

    foreach (bounce; 0 .. 4) {
        double t, refl;
        Vec3 n, col;
        if (!intersectScene(ro, rd, t, n, col, refl)) {
            double sky = 0.5 * (rd.y + 1.0);
            Vec3 bg = Vec3(0.15 + 0.35 * sky, 0.25 + 0.45 * sky, 0.45 + 0.50 * sky);
            accum = vadd(accum, vmul(bg, weight));
            break;
        }

        Vec3 p = vadd(ro, vmul(rd, t));
        Vec3 to_l = vsub(light_pos, p);
        double ldist = sqrt(vdot(to_l, to_l));
        Vec3 ldir = vmul(to_l, 1.0 / ldist);

        double diff = 0.0;
        double spec = 0.0;
        if (!inShadow(vadd(p, vmul(n, 1e-4)), ldir, ldist)) {
            double ndl = vdot(n, ldir);
            if (ndl > 0.0) {
                diff = ndl;
                Vec3 hvec = vnorm(vsub(ldir, rd));
                double ndh = vdot(n, hvec);
                if (ndh > 0.0) {
                    double p2 = ndh * ndh;
                    double p4 = p2 * p2;
                    double p8 = p4 * p4;
                    double p16 = p8 * p8;
                    spec = p16 * p16 * 0.6;
                }
            }
        }

        double shade = 0.14 + 0.86 * diff;
        Vec3 local_c = Vec3(col.x * shade + spec, col.y * shade + spec, col.z * shade + spec);
        accum = vadd(accum, vmul(local_c, weight * (1.0 - refl)));
        weight *= refl;
        if (weight < 0.01) break;

        double rdn = vdot(rd, n);
        rd = vnorm(vsub(rd, vmul(n, 2.0 * rdn)));
        ro = vadd(p, vmul(n, 1e-4));
    }
    return accum;
}

final class Worker : Thread {
    int tid;
    double* row_r;
    double* row_g;
    double* row_b;

    this(int tid, double* rr, double* rg, double* rb) {
        this.tid = tid;
        this.row_r = rr;
        this.row_g = rg;
        this.row_b = rb;
        super(&run);
    }

    private void run() {
        Vec3 cam = Vec3(0.0, 0.35, 1.2);
        immutable double inv_aa = 1.0 / cast(double)(AA * AA);
        for (int y = tid; y < HEIGHT; y += THREADS) {
            double rr = 0.0, rg = 0.0, rb = 0.0;
            for (int x = 0; x < WIDTH; x++) {
                double pr = 0.0, pg = 0.0, pb = 0.0;
                for (int sy = 0; sy < AA; sy++) {
                    double v = 1.0 - 2.0 * (cast(double)y + (cast(double)sy + 0.5) / cast(double)AA) / cast(double)HEIGHT;
                    for (int sx = 0; sx < AA; sx++) {
                        double u = 2.0 * (cast(double)x + (cast(double)sx + 0.5) / cast(double)AA) / cast(double)WIDTH - 1.0;
                        Vec3 rd = vnorm(Vec3(u, v, -1.6));
                        Vec3 c = traceRay(cam, rd);
                        pr += c.x > 1.0 ? 1.0 : (c.x < 0.0 ? 0.0 : c.x);
                        pg += c.y > 1.0 ? 1.0 : (c.y < 0.0 ? 0.0 : c.y);
                        pb += c.z > 1.0 ? 1.0 : (c.z < 0.0 ? 0.0 : c.z);
                    }
                }
                rr += pr * inv_aa;
                rg += pg * inv_aa;
                rb += pb * inv_aa;
            }
            row_r[y] = rr;
            row_g[y] = rg;
            row_b[y] = rb;
        }
    }
}

void main() {
    double* rr = cast(double*)malloc(HEIGHT * double.sizeof);
    double* rg = cast(double*)malloc(HEIGHT * double.sizeof);
    double* rb = cast(double*)malloc(HEIGHT * double.sizeof);
    if (rr is null || rg is null || rb is null) abort();
    scope(exit) {
        free(rr);
        free(rg);
        free(rb);
    }

    Worker[THREADS] workers;
    foreach (t; 0 .. THREADS) {
        workers[t] = new Worker(cast(int)t, rr, rg, rb);
        workers[t].start();
    }
    foreach (t; 0 .. THREADS) {
        workers[t].join();
    }

    double sum_r = 0.0, sum_g = 0.0, sum_b = 0.0;
    for (int y = 0; y < HEIGHT; y++) {
        sum_r += rr[y];
        sum_g += rg[y];
        sum_b += rb[y];
    }

    long qr = cast(long)(sum_r * 100.0 + 0.5);
    long qg = cast(long)(sum_g * 100.0 + 0.5);
    long qb = cast(long)(sum_b * 100.0 + 0.5);
    printf("RESULT=%lld:%lld:%lld\n", qr, qg, qb);
}
