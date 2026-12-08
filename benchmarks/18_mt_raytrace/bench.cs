using System;
using System.Globalization;
using System.Runtime.CompilerServices;
using System.Threading;

readonly struct Vec3
{
    public readonly double X, Y, Z;

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public Vec3(double x, double y, double z)
    {
        X = x;
        Y = y;
        Z = z;
    }
}

readonly struct Sphere
{
    public readonly Vec3 Center;
    public readonly double Radius;
    public readonly Vec3 Color;
    public readonly double Refl;

    public Sphere(Vec3 center, double radius, Vec3 color, double refl)
    {
        Center = center;
        Radius = radius;
        Color = color;
        Refl = refl;
    }
}

class Program
{
    const int Width = 1024;
    const int Height = 1024;
    const int AA = 4;
    const int NumThreads = 16;

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    static Vec3 VAdd(Vec3 a, Vec3 b) => new Vec3(a.X + b.X, a.Y + b.Y, a.Z + b.Z);

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    static Vec3 VSub(Vec3 a, Vec3 b) => new Vec3(a.X - b.X, a.Y - b.Y, a.Z - b.Z);

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    static Vec3 VMul(Vec3 a, double s) => new Vec3(a.X * s, a.Y * s, a.Z * s);

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    static double VDot(Vec3 a, Vec3 b) => a.X * b.X + a.Y * b.Y + a.Z * b.Z;

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    static Vec3 VNorm(Vec3 a)
    {
        double inv = 1.0 / Math.Sqrt(VDot(a, a));
        return VMul(a, inv);
    }

    static readonly Sphere[] Spheres =
    {
        new Sphere(new Vec3( 0.0,  0.0, -4.5), 1.0,  new Vec3(0.90, 0.25, 0.20), 0.35),
        new Sphere(new Vec3(-2.1, -0.2, -5.2), 0.8,  new Vec3(0.20, 0.85, 0.30), 0.25),
        new Sphere(new Vec3( 2.0,  0.1, -5.0), 0.9,  new Vec3(0.20, 0.45, 0.95), 0.45),
        new Sphere(new Vec3(-0.8,  1.2, -6.2), 0.7,  new Vec3(0.95, 0.85, 0.20), 0.30),
        new Sphere(new Vec3( 1.1, -0.4, -3.2), 0.45, new Vec3(0.85, 0.30, 0.90), 0.50),
        new Sphere(new Vec3(-1.2, -0.55, -3.4), 0.35, new Vec3(0.25, 0.90, 0.90), 0.40),
    };

    static bool IntersectScene(Vec3 ro, Vec3 rd, out double outT, out Vec3 outN, out Vec3 outCol, out double outRefl)
    {
        double bestT = 1e30;
        bool hit = false;
        outN = default;
        outCol = default;
        outRefl = 0.0;

        Sphere[] spheres = Spheres;
        for (int i = 0; i < spheres.Length; i++)
        {
            Sphere sp = spheres[i];
            Vec3 oc = VSub(ro, sp.Center);
            double b = VDot(oc, rd);
            double c = VDot(oc, oc) - sp.Radius * sp.Radius;
            double disc = b * b - c;
            if (disc > 0.0)
            {
                double s = Math.Sqrt(disc);
                double t = -b - s;
                if (t < 1e-4) t = -b + s;
                if (t > 1e-4 && t < bestT)
                {
                    bestT = t;
                    Vec3 p = VAdd(ro, VMul(rd, t));
                    outN = VMul(VSub(p, sp.Center), 1.0 / sp.Radius);
                    outCol = sp.Color;
                    outRefl = sp.Refl;
                    hit = true;
                }
            }
        }

        if (rd.Y < -1e-6 || rd.Y > 1e-6)
        {
            double t = (-1.0 - ro.Y) / rd.Y;
            if (t > 1e-4 && t < bestT)
            {
                bestT = t;
                Vec3 p = VAdd(ro, VMul(rd, t));
                int cx = (int)Math.Floor(p.X * 1.5);
                int cz = (int)Math.Floor(p.Z * 1.5);
                int chk = (cx + cz) & 1;
                outN = new Vec3(0.0, 1.0, 0.0);
                outCol = chk != 0 ? new Vec3(0.85, 0.85, 0.85) : new Vec3(0.20, 0.22, 0.26);
                outRefl = 0.20;
                hit = true;
            }
        }

        outT = bestT;
        return hit;
    }

    static bool InShadow(Vec3 p, Vec3 ldir, double maxD)
    {
        Sphere[] spheres = Spheres;
        for (int i = 0; i < spheres.Length; i++)
        {
            Sphere sp = spheres[i];
            Vec3 oc = VSub(p, sp.Center);
            double b = VDot(oc, ldir);
            double c = VDot(oc, oc) - sp.Radius * sp.Radius;
            double disc = b * b - c;
            if (disc > 0.0)
            {
                double s = Math.Sqrt(disc);
                double t = -b - s;
                if (t > 1e-4 && t < maxD) return true;
            }
        }
        return false;
    }

    static Vec3 TraceRay(Vec3 ro, Vec3 rd)
    {
        Vec3 lightPos = new Vec3(4.0, 6.0, -1.0);
        Vec3 accum = new Vec3(0.0, 0.0, 0.0);
        double weight = 1.0;

        for (int bounce = 0; bounce < 4; bounce++)
        {
            if (!IntersectScene(ro, rd, out double t, out Vec3 n, out Vec3 col, out double refl))
            {
                double sky = 0.5 * (rd.Y + 1.0);
                Vec3 bg = new Vec3(0.15 + 0.35 * sky, 0.25 + 0.45 * sky, 0.45 + 0.50 * sky);
                accum = VAdd(accum, VMul(bg, weight));
                break;
            }

            Vec3 p = VAdd(ro, VMul(rd, t));
            Vec3 toL = VSub(lightPos, p);
            double ldist = Math.Sqrt(VDot(toL, toL));
            Vec3 ldir = VMul(toL, 1.0 / ldist);

            double diff = 0.0;
            double spec = 0.0;
            if (!InShadow(VAdd(p, VMul(n, 1e-4)), ldir, ldist))
            {
                double ndl = VDot(n, ldir);
                if (ndl > 0.0)
                {
                    diff = ndl;
                    Vec3 hvec = VNorm(VSub(ldir, rd));
                    double ndh = VDot(n, hvec);
                    if (ndh > 0.0)
                    {
                        double p2 = ndh * ndh;
                        double p4 = p2 * p2;
                        double p8 = p4 * p4;
                        double p16 = p8 * p8;
                        spec = p16 * p16 * 0.6;
                    }
                }
            }

            double shade = 0.14 + 0.86 * diff;
            Vec3 localC = new Vec3(
                col.X * shade + spec,
                col.Y * shade + spec,
                col.Z * shade + spec);
            accum = VAdd(accum, VMul(localC, weight * (1.0 - refl)));
            weight *= refl;
            if (weight < 0.01) break;

            double rdn = VDot(rd, n);
            rd = VNorm(VSub(rd, VMul(n, 2.0 * rdn)));
            ro = VAdd(p, VMul(n, 1e-4));
        }
        return accum;
    }

    static void RunWorker(int tid, double[] rowR, double[] rowG, double[] rowB)
    {
        Vec3 cam = new Vec3(0.0, 0.35, 1.2);
        double invAA = 1.0 / (AA * AA);
        for (int y = tid; y < Height; y += NumThreads)
        {
            double rr = 0.0, rg = 0.0, rb = 0.0;
            for (int x = 0; x < Width; x++)
            {
                double pr = 0.0, pg = 0.0, pb = 0.0;
                for (int sy = 0; sy < AA; sy++)
                {
                    double v = 1.0 - 2.0 * (y + (sy + 0.5) / AA) / Height;
                    for (int sx = 0; sx < AA; sx++)
                    {
                        double u = 2.0 * (x + (sx + 0.5) / AA) / Width - 1.0;
                        Vec3 rd = VNorm(new Vec3(u, v, -1.6));
                        Vec3 c = TraceRay(cam, rd);
                        pr += c.X > 1.0 ? 1.0 : (c.X < 0.0 ? 0.0 : c.X);
                        pg += c.Y > 1.0 ? 1.0 : (c.Y < 0.0 ? 0.0 : c.Y);
                        pb += c.Z > 1.0 ? 1.0 : (c.Z < 0.0 ? 0.0 : c.Z);
                    }
                }
                rr += pr * invAA;
                rg += pg * invAA;
                rb += pb * invAA;
            }
            rowR[y] = rr;
            rowG[y] = rg;
            rowB[y] = rb;
        }
    }

    static void Main()
    {
        double[] rr = new double[Height];
        double[] rg = new double[Height];
        double[] rb = new double[Height];

        Thread[] threads = new Thread[NumThreads];
        for (int t = 0; t < NumThreads; t++)
        {
            int tid = t;
            threads[t] = new Thread(() => RunWorker(tid, rr, rg, rb));
            threads[t].Start();
        }
        for (int t = 0; t < NumThreads; t++)
        {
            threads[t].Join();
        }

        double sumR = 0.0, sumG = 0.0, sumB = 0.0;
        for (int y = 0; y < Height; y++)
        {
            sumR += rr[y];
            sumG += rg[y];
            sumB += rb[y];
        }

        long qr = (long)(sumR * 100.0 + 0.5);
        long qg = (long)(sumG * 100.0 + 0.5);
        long qb = (long)(sumB * 100.0 + 0.5);
        Console.WriteLine(string.Create(CultureInfo.InvariantCulture, $"RESULT={qr}:{qg}:{qb}"));
    }
}
