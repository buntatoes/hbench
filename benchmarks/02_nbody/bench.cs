using System;
using System.Globalization;

struct Vec3
{
    public double X, Y, Z;

    public Vec3(double x, double y, double z)
    {
        X = x;
        Y = y;
        Z = z;
    }
}

struct Body
{
    public Vec3 Pos;
    public Vec3 Vel;
    public double Mass;

    public Body(Vec3 pos, Vec3 vel, double mass)
    {
        Pos = pos;
        Vel = vel;
        Mass = mass;
    }
}

class Program
{
    static void Advance(Body[] bodies, double dt)
    {
        int n = bodies.Length;
        for (int i = 0; i < n; i++)
        {
            Body bi = bodies[i];
            for (int j = i + 1; j < n; j++)
            {
                Body bj = bodies[j];
                double dx = bi.Pos.X - bj.Pos.X;
                double dy = bi.Pos.Y - bj.Pos.Y;
                double dz = bi.Pos.Z - bj.Pos.Z;
                double dist2 = dx * dx + dy * dy + dz * dz;
                double dist = Math.Sqrt(dist2);
                double mag = dt / (dist2 * dist);
                double mj = bj.Mass * mag;
                double mi = bi.Mass * mag;
                bi.Vel.X -= dx * mj;
                bi.Vel.Y -= dy * mj;
                bi.Vel.Z -= dz * mj;
                bj.Vel.X += dx * mi;
                bj.Vel.Y += dy * mi;
                bj.Vel.Z += dz * mi;
                bodies[j] = bj;
            }
            bodies[i] = bi;
        }
        for (int i = 0; i < n; i++)
        {
            bodies[i].Pos.X += bodies[i].Vel.X * dt;
            bodies[i].Pos.Y += bodies[i].Vel.Y * dt;
            bodies[i].Pos.Z += bodies[i].Vel.Z * dt;
        }
    }

    static double Energy(Body[] bodies)
    {
        int n = bodies.Length;
        double e = 0.0;
        for (int i = 0; i < n; i++)
        {
            Body bi = bodies[i];
            e += 0.5 * bi.Mass * (bi.Vel.X * bi.Vel.X + bi.Vel.Y * bi.Vel.Y + bi.Vel.Z * bi.Vel.Z);
            for (int j = i + 1; j < n; j++)
            {
                Body bj = bodies[j];
                double dx = bi.Pos.X - bj.Pos.X;
                double dy = bi.Pos.Y - bj.Pos.Y;
                double dz = bi.Pos.Z - bj.Pos.Z;
                e -= (bi.Mass * bj.Mass) / Math.Sqrt(dx * dx + dy * dy + dz * dz);
            }
        }
        return e;
    }

    static void Main()
    {
        const double pi = 3.141592653589793;
        const double solar = 4.0 * pi * pi;
        const double days = 365.24;

        Body[] bs =
        {
            new Body(
                new Vec3(0.0, 0.0, 0.0),
                new Vec3(0.0, 0.0, 0.0),
                solar),
            new Body(
                new Vec3(4.8414314424647209, -1.16032004402742839, -0.103622044471123109),
                new Vec3(0.00166007664274403694 * days, 0.00769901118419740425 * days, -0.0000690460016972063023 * days),
                0.000954791938424326609 * solar),
            new Body(
                new Vec3(8.34336671824457987, 4.12479856412430479, -0.403523417114321381),
                new Vec3(-0.00276742510726862411 * days, 0.00499852801234917238 * days, 0.0000230417297573763929 * days),
                0.000285885980666130812 * solar),
            new Body(
                new Vec3(12.894369562139131, -15.1111514016986312, -0.223307578892655734),
                new Vec3(0.00296460137564761618 * days, 0.0023784717395948095 * days, -0.0000296589568540237556 * days),
                0.0000436624404335156298 * solar),
            new Body(
                new Vec3(15.3796971148509165, -25.9193146099879641, 0.179258772950371181),
                new Vec3(0.00268067772490389322 * days, 0.00162824170038242295 * days, -0.000095159225451971587 * days),
                0.0000515138902046611451 * solar),
        };

        double px = 0.0, py = 0.0, pz = 0.0;
        for (int i = 0; i < 5; i++)
        {
            px += bs[i].Vel.X * bs[i].Mass;
            py += bs[i].Vel.Y * bs[i].Mass;
            pz += bs[i].Vel.Z * bs[i].Mass;
        }
        bs[0].Vel.X = -px / solar;
        bs[0].Vel.Y = -py / solar;
        bs[0].Vel.Z = -pz / solar;

        for (long step = 0; step < 20000000L; step++)
        {
            Advance(bs, 0.01);
        }

        double e = Energy(bs);
        long scaled = (long)(e * 1000000000.0 + (e < 0.0 ? -0.5 : 0.5));
        Console.WriteLine(string.Create(CultureInfo.InvariantCulture, $"RESULT={scaled}"));
    }
}
