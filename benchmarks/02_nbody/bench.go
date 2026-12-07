package main

import (
	"fmt"
	"math"
)

type Vec3 struct {
	x, y, z float64
}

type Body struct {
	pos  Vec3
	vel  Vec3
	mass float64
}

func advance(bodies []Body, dt float64) {
	n := len(bodies)
	for i := 0; i < n; i++ {
		bi := bodies[i]
		for j := i + 1; j < n; j++ {
			bj := bodies[j]
			dx := bi.pos.x - bj.pos.x
			dy := bi.pos.y - bj.pos.y
			dz := bi.pos.z - bj.pos.z
			dist2 := dx*dx + dy*dy + dz*dz
			dist := math.Sqrt(dist2)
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
	for i := 0; i < n; i++ {
		bodies[i].pos.x += bodies[i].vel.x * dt
		bodies[i].pos.y += bodies[i].vel.y * dt
		bodies[i].pos.z += bodies[i].vel.z * dt
	}
}

func energy(bodies []Body) float64 {
	n := len(bodies)
	e := 0.0
	for i := 0; i < n; i++ {
		bi := bodies[i]
		e += 0.5 * bi.mass * (bi.vel.x*bi.vel.x + bi.vel.y*bi.vel.y + bi.vel.z*bi.vel.z)
		for j := i + 1; j < n; j++ {
			bj := bodies[j]
			dx := bi.pos.x - bj.pos.x
			dy := bi.pos.y - bj.pos.y
			dz := bi.pos.z - bj.pos.z
			e -= (bi.mass * bj.mass) / math.Sqrt(dx*dx+dy*dy+dz*dz)
		}
	}
	return e
}

func main() {
	const pi = 3.141592653589793
	const solar = 4.0 * pi * pi
	const days = 365.24

	bs := [5]Body{
		{Vec3{0.0, 0.0, 0.0}, Vec3{0.0, 0.0, 0.0}, solar},
		{Vec3{4.8414314424647209, -1.16032004402742839, -0.103622044471123109},
			Vec3{0.00166007664274403694 * days, 0.00769901118419740425 * days, -0.0000690460016972063023 * days},
			0.000954791938424326609 * solar},
		{Vec3{8.34336671824457987, 4.12479856412430479, -0.403523417114321381},
			Vec3{-0.00276742510726862411 * days, 0.00499852801234917238 * days, 0.0000230417297573763929 * days},
			0.000285885980666130812 * solar},
		{Vec3{12.894369562139131, -15.1111514016986312, -0.223307578892655734},
			Vec3{0.00296460137564761618 * days, 0.0023784717395948095 * days, -0.0000296589568540237556 * days},
			0.0000436624404335156298 * solar},
		{Vec3{15.3796971148509165, -25.9193146099879641, 0.179258772950371181},
			Vec3{0.00268067772490389322 * days, 0.00162824170038242295 * days, -0.000095159225451971587 * days},
			0.0000515138902046611451 * solar},
	}

	var px, py, pz float64
	for i := 0; i < 5; i++ {
		px += bs[i].vel.x * bs[i].mass
		py += bs[i].vel.y * bs[i].mass
		pz += bs[i].vel.z * bs[i].mass
	}
	bs[0].vel.x = -px / solar
	bs[0].vel.y = -py / solar
	bs[0].vel.z = -pz / solar

	slice := bs[:]
	for step := 0; step < 20000000; step++ {
		advance(slice, 0.01)
	}

	e := energy(slice)
	adj := 0.5
	if e < 0.0 {
		adj = -0.5
	}
	scaled := int64(e*1000000000.0 + adj)
	fmt.Printf("RESULT=%d\n", scaled)
}
