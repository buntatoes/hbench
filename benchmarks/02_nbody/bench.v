module main

import math

struct Vec3 {
mut:
	x f64
	y f64
	z f64
}

struct Body {
mut:
	pos  Vec3
	vel  Vec3
	mass f64
}

fn advance(mut bodies [5]Body, dt f64) {
	for i := 0; i < 5; i++ {
		mut bi := bodies[i]
		for j := i + 1; j < 5; j++ {
			mut bj := bodies[j]
			dx := bi.pos.x - bj.pos.x
			dy := bi.pos.y - bj.pos.y
			dz := bi.pos.z - bj.pos.z
			dist2 := dx * dx + dy * dy + dz * dz
			dist := math.sqrt(dist2)
			mag := dt / (dist2 * dist)
			mj := bj.mass * mag
			mi := bi.mass * mag
			bi.vel.x -= dx * mj
			bi.vel.y -= dy * mj
			bi.vel.z -= dz * mj
			bj.vel.x += dx * mi
			bj.vel.y += dy * mi
			bj.vel.z += dz * mi
			bodies[j] = bj
		}
		bodies[i] = bi
	}
	for i := 0; i < 5; i++ {
		bodies[i].pos.x += bodies[i].vel.x * dt
		bodies[i].pos.y += bodies[i].vel.y * dt
		bodies[i].pos.z += bodies[i].vel.z * dt
	}
}

fn energy(bodies &[5]Body) f64 {
	mut e := 0.0
	for i := 0; i < 5; i++ {
		bi := bodies[i]
		e += 0.5 * bi.mass * (bi.vel.x * bi.vel.x + bi.vel.y * bi.vel.y + bi.vel.z * bi.vel.z)
		for j := i + 1; j < 5; j++ {
			bj := bodies[j]
			dx := bi.pos.x - bj.pos.x
			dy := bi.pos.y - bj.pos.y
			dz := bi.pos.z - bj.pos.z
			e -= (bi.mass * bj.mass) / math.sqrt(dx * dx + dy * dy + dz * dz)
		}
	}
	return e
}

fn main() {
	pi := 3.141592653589793
	solar := 4.0 * pi * pi
	days := 365.24

	mut bs := [5]Body{}
	bs[0] = Body{Vec3{0.0, 0.0, 0.0}, Vec3{0.0, 0.0, 0.0}, solar}
	bs[1] = Body{
		pos:  Vec3{4.8414314424647209, -1.16032004402742839, -0.103622044471123109}
		vel:  Vec3{0.00166007664274403694 * days, 0.00769901118419740425 * days, -0.0000690460016972063023 * days}
		mass: 0.000954791938424326609 * solar
	}
	bs[2] = Body{
		pos:  Vec3{8.34336671824457987, 4.12479856412430479, -0.403523417114321381}
		vel:  Vec3{-0.00276742510726862411 * days, 0.00499852801234917238 * days, 0.0000230417297573763929 * days}
		mass: 0.000285885980666130812 * solar
	}
	bs[3] = Body{
		pos:  Vec3{12.894369562139131, -15.1111514016986312, -0.223307578892655734}
		vel:  Vec3{0.00296460137564761618 * days, 0.0023784717395948095 * days, -0.0000296589568540237556 * days}
		mass: 0.0000436624404335156298 * solar
	}
	bs[4] = Body{
		pos:  Vec3{15.3796971148509165, -25.9193146099879641, 0.179258772950371181}
		vel:  Vec3{0.00268067772490389322 * days, 0.00162824170038242295 * days, -0.000095159225451971587 * days}
		mass: 0.0000515138902046611451 * solar
	}

	mut px := 0.0
	mut py := 0.0
	mut pz := 0.0
	for i := 0; i < 5; i++ {
		px += bs[i].vel.x * bs[i].mass
		py += bs[i].vel.y * bs[i].mass
		pz += bs[i].vel.z * bs[i].mass
	}
	bs[0].vel.x = -px / solar
	bs[0].vel.y = -py / solar
	bs[0].vel.z = -pz / solar

	for _ in 0 .. 20_000_000 {
		advance(mut bs, 0.01)
	}

	e := energy(&bs)
	scaled := i64(e * 1_000_000_000.0 + if e < 0.0 { -0.5 } else { 0.5 })
	println('RESULT=${scaled}')
}
