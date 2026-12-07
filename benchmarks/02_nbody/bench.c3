module bench;

import std::io;
import std::math;

struct Vec3
{
	double x;
	double y;
	double z;
}

struct Body
{
	Vec3 pos;
	Vec3 vel;
	double mass;
}

fn void advance(Body[] bodies, double dt)
{
	usz n = bodies.len;
	for (usz i = 0; i < n; i++)
	{
		Body bi = bodies[i];
		for (usz j = i + 1; j < n; j++)
		{
			Body bj = bodies[j];
			double dx = bi.pos.x - bj.pos.x;
			double dy = bi.pos.y - bj.pos.y;
			double dz = bi.pos.z - bj.pos.z;
			double dist2 = dx * dx + dy * dy + dz * dz;
			double dist = math::sqrt(dist2);
			double mag = dt / (dist2 * dist);
			double mj = bj.mass * mag;
			double mi = bi.mass * mag;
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
	for (usz i = 0; i < n; i++)
	{
		bodies[i].pos.x += bodies[i].vel.x * dt;
		bodies[i].pos.y += bodies[i].vel.y * dt;
		bodies[i].pos.z += bodies[i].vel.z * dt;
	}
}

fn double energy(Body[] bodies)
{
	usz n = bodies.len;
	double e = 0.0;
	for (usz i = 0; i < n; i++)
	{
		Body bi = bodies[i];
		e += 0.5 * bi.mass * (bi.vel.x * bi.vel.x + bi.vel.y * bi.vel.y + bi.vel.z * bi.vel.z);
		for (usz j = i + 1; j < n; j++)
		{
			Body bj = bodies[j];
			double dx = bi.pos.x - bj.pos.x;
			double dy = bi.pos.y - bj.pos.y;
			double dz = bi.pos.z - bj.pos.z;
			e -= (bi.mass * bj.mass) / math::sqrt(dx * dx + dy * dy + dz * dz);
		}
	}
	return e;
}

fn int main()
{
	const double PI = 3.141592653589793;
	const double SOLAR = 4.0 * PI * PI;
	const double DAYS = 365.24;

	Body[5] bs = {
		{ { 0.0, 0.0, 0.0 }, { 0.0, 0.0, 0.0 }, SOLAR },
		{ { 4.8414314424647209, -1.16032004402742839, -0.103622044471123109 },
		  { 0.00166007664274403694 * DAYS, 0.00769901118419740425 * DAYS, -0.0000690460016972063023 * DAYS },
		  0.000954791938424326609 * SOLAR },
		{ { 8.34336671824457987, 4.12479856412430479, -0.403523417114321381 },
		  { -0.00276742510726862411 * DAYS, 0.00499852801234917238 * DAYS, 0.0000230417297573763929 * DAYS },
		  0.000285885980666130812 * SOLAR },
		{ { 12.894369562139131, -15.1111514016986312, -0.223307578892655734 },
		  { 0.00296460137564761618 * DAYS, 0.0023784717395948095 * DAYS, -0.0000296589568540237556 * DAYS },
		  0.0000436624404335156298 * SOLAR },
		{ { 15.3796971148509165, -25.9193146099879641, 0.179258772950371181 },
		  { 0.00268067772490389322 * DAYS, 0.00162824170038242295 * DAYS, -0.000095159225451971587 * DAYS },
		  0.0000515138902046611451 * SOLAR },
	};

	double px = 0.0;
	double py = 0.0;
	double pz = 0.0;
	for (usz i = 0; i < 5; i++)
	{
		px += bs[i].vel.x * bs[i].mass;
		py += bs[i].vel.y * bs[i].mass;
		pz += bs[i].vel.z * bs[i].mass;
	}
	bs[0].vel.x = -px / SOLAR;
	bs[0].vel.y = -py / SOLAR;
	bs[0].vel.z = -pz / SOLAR;

	for (long step = 0; step < 20_000_000; step++)
	{
		advance(&bs, 0.01);
	}

	double e = energy(&bs);
	long scaled = (long)(e * 1000000000.0 + (e < 0.0 ? -0.5 : 0.5));
	io::printfn("RESULT=%d", scaled);
	return 0;
}
