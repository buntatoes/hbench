module main

import math
import sync

const width = 1024
const height = 1024
const aa = 4
const num_threads = 16

struct Vec3 {
	x f64
	y f64
	z f64
}

struct Sphere {
	center Vec3
	radius f64
	color  Vec3
	refl   f64
}

struct HitInfo {
	hit  bool
	t    f64
	n    Vec3
	col  Vec3
	refl f64
}

fn vadd(a Vec3, b Vec3) Vec3 { return Vec3{a.x + b.x, a.y + b.y, a.z + b.z} }
fn vsub(a Vec3, b Vec3) Vec3 { return Vec3{a.x - b.x, a.y - b.y, a.z - b.z} }
fn vmul(a Vec3, s f64) Vec3 { return Vec3{a.x * s, a.y * s, a.z * s} }
fn vdot(a Vec3, b Vec3) f64 { return a.x * b.x + a.y * b.y + a.z * b.z }
fn vnorm(a Vec3) Vec3 {
	inv := 1.0 / math.sqrt(vdot(a, a))
	return vmul(a, inv)
}

const spheres = [
	Sphere{Vec3{0.0, 0.0, -4.5}, 1.0, Vec3{0.90, 0.25, 0.20}, 0.35},
	Sphere{Vec3{-2.1, -0.2, -5.2}, 0.8, Vec3{0.20, 0.85, 0.30}, 0.25},
	Sphere{Vec3{2.0, 0.1, -5.0}, 0.9, Vec3{0.20, 0.45, 0.95}, 0.45},
	Sphere{Vec3{-0.8, 1.2, -6.2}, 0.7, Vec3{0.95, 0.85, 0.20}, 0.30},
	Sphere{Vec3{1.1, -0.4, -3.2}, 0.45, Vec3{0.85, 0.30, 0.90}, 0.50},
	Sphere{Vec3{-1.2, -0.55, -3.4}, 0.35, Vec3{0.25, 0.90, 0.90}, 0.40},
]

fn intersect_scene(ro Vec3, rd Vec3) HitInfo {
	mut best_t := 1e30
	mut hit := false
	mut n := Vec3{}
	mut col := Vec3{}
	mut refl := 0.0

	for i := 0; i < 6; i++ {
		sp := spheres[i]
		oc := vsub(ro, sp.center)
		b := vdot(oc, rd)
		c := vdot(oc, oc) - sp.radius * sp.radius
		disc := b * b - c
		if disc > 0.0 {
			s := math.sqrt(disc)
			mut t := -b - s
			if t < 1e-4 {
				t = -b + s
			}
			if t > 1e-4 && t < best_t {
				best_t = t
				p := vadd(ro, vmul(rd, t))
				n = vmul(vsub(p, sp.center), 1.0 / sp.radius)
				col = sp.color
				refl = sp.refl
				hit = true
			}
		}
	}

	if rd.y < -1e-6 || rd.y > 1e-6 {
		t := (-1.0 - ro.y) / rd.y
		if t > 1e-4 && t < best_t {
			best_t = t
			p := vadd(ro, vmul(rd, t))
			cx := int(math.floor(p.x * 1.5))
			cz := int(math.floor(p.z * 1.5))
			chk := (cx + cz) & 1
			n = Vec3{0.0, 1.0, 0.0}
			col = if chk != 0 { Vec3{0.85, 0.85, 0.85} } else { Vec3{0.20, 0.22, 0.26} }
			refl = 0.20
			hit = true
		}
	}

	return HitInfo{hit, best_t, n, col, refl}
}

fn in_shadow(p Vec3, ldir Vec3, max_d f64) bool {
	for i := 0; i < 6; i++ {
		sp := spheres[i]
		oc := vsub(p, sp.center)
		b := vdot(oc, ldir)
		c := vdot(oc, oc) - sp.radius * sp.radius
		disc := b * b - c
		if disc > 0.0 {
			s := math.sqrt(disc)
			t := -b - s
			if t > 1e-4 && t < max_d {
				return true
			}
		}
	}
	return false
}

fn trace_ray(ro_in Vec3, rd_in Vec3) Vec3 {
	light_pos := Vec3{4.0, 6.0, -1.0}
	mut ro := ro_in
	mut rd := rd_in
	mut accum := Vec3{0.0, 0.0, 0.0}
	mut weight := 1.0

	for bounce := 0; bounce < 4; bounce++ {
		h := intersect_scene(ro, rd)
		if !h.hit {
			sky := 0.5 * (rd.y + 1.0)
			bg := Vec3{0.15 + 0.35 * sky, 0.25 + 0.45 * sky, 0.45 + 0.50 * sky}
			accum = vadd(accum, vmul(bg, weight))
			break
		}

		p := vadd(ro, vmul(rd, h.t))
		to_l := vsub(light_pos, p)
		ldist := math.sqrt(vdot(to_l, to_l))
		ldir := vmul(to_l, 1.0 / ldist)

		mut diff := 0.0
		mut spec := 0.0
		if !in_shadow(vadd(p, vmul(h.n, 1e-4)), ldir, ldist) {
			ndl := vdot(h.n, ldir)
			if ndl > 0.0 {
				diff = ndl
				hvec := vnorm(vsub(ldir, rd))
				ndh := vdot(h.n, hvec)
				if ndh > 0.0 {
					p2 := ndh * ndh
					p4 := p2 * p2
					p8 := p4 * p4
					p16 := p8 * p8
					spec = p16 * p16 * 0.6
				}
			}
		}

		shade := 0.14 + 0.86 * diff
		local_c := Vec3{h.col.x * shade + spec, h.col.y * shade + spec, h.col.z * shade + spec}
		accum = vadd(accum, vmul(local_c, weight * (1.0 - h.refl)))
		weight *= h.refl
		if weight < 0.01 {
			break
		}

		rdn := vdot(rd, h.n)
		rd = vnorm(vsub(rd, vmul(h.n, 2.0 * rdn)))
		ro = vadd(p, vmul(h.n, 1e-4))
	}
	return accum
}

fn worker(tid int, row_r &f64, row_g &f64, row_b &f64, mut wg sync.WaitGroup) {
	defer {
		wg.done()
	}
	cam := Vec3{0.0, 0.35, 1.2}
	inv_aa := 1.0 / f64(aa * aa)
	unsafe {
		mut rrp := row_r
		mut rgp := row_g
		mut rbp := row_b
		for y := tid; y < height; y += num_threads {
			mut rr := 0.0
			mut rg := 0.0
			mut rb := 0.0
			for x := 0; x < width; x++ {
				mut pr := 0.0
				mut pg := 0.0
				mut pb := 0.0
				for sy := 0; sy < aa; sy++ {
					v := 1.0 - 2.0 * (f64(y) + (f64(sy) + 0.5) / f64(aa)) / f64(height)
					for sx := 0; sx < aa; sx++ {
						u := 2.0 * (f64(x) + (f64(sx) + 0.5) / f64(aa)) / f64(width) - 1.0
						rd := vnorm(Vec3{u, v, -1.6})
						c := trace_ray(cam, rd)
						pr += if c.x > 1.0 { 1.0 } else if c.x < 0.0 { 0.0 } else { c.x }
						pg += if c.y > 1.0 { 1.0 } else if c.y < 0.0 { 0.0 } else { c.y }
						pb += if c.z > 1.0 { 1.0 } else if c.z < 0.0 { 0.0 } else { c.z }
					}
				}
				rr += pr * inv_aa
				rg += pg * inv_aa
				rb += pb * inv_aa
			}
			rrp[y] = rr
			rgp[y] = rg
			rbp[y] = rb
		}
	}
}

fn main() {
	mut rr := []f64{len: height}
	mut rg := []f64{len: height}
	mut rb := []f64{len: height}

	mut wg := sync.new_waitgroup()
	wg.add(num_threads)
	unsafe {
		rrp := &f64(rr.data)
		rgp := &f64(rg.data)
		rbp := &f64(rb.data)
		for t in 0 .. num_threads {
			spawn worker(t, rrp, rgp, rbp, mut wg)
		}
	}
	wg.wait()

	mut sum_r := 0.0
	mut sum_g := 0.0
	mut sum_b := 0.0
	for y := 0; y < height; y++ {
		sum_r += rr[y]
		sum_g += rg[y]
		sum_b += rb[y]
	}

	qr := i64(sum_r * 100.0 + 0.5)
	qg := i64(sum_g * 100.0 + 0.5)
	qb := i64(sum_b * 100.0 + 0.5)
	println('RESULT=${qr}:${qg}:${qb}')
}
