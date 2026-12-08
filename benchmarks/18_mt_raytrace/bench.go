package main

import (
	"fmt"
	"math"
	"sync"
)

const (
	width      = 1024
	height     = 1024
	aa         = 4
	numThreads = 16
)

type Vec3 struct {
	x, y, z float64
}

type Sphere struct {
	center Vec3
	radius float64
	color  Vec3
	refl   float64
}

func vadd(a, b Vec3) Vec3         { return Vec3{a.x + b.x, a.y + b.y, a.z + b.z} }
func vsub(a, b Vec3) Vec3         { return Vec3{a.x - b.x, a.y - b.y, a.z - b.z} }
func vmul(a Vec3, s float64) Vec3 { return Vec3{a.x * s, a.y * s, a.z * s} }
func vdot(a, b Vec3) float64      { return a.x*b.x + a.y*b.y + a.z*b.z }
func vnorm(a Vec3) Vec3 {
	inv := 1.0 / math.Sqrt(vdot(a, a))
	return vmul(a, inv)
}

var spheres = [6]Sphere{
	{Vec3{0.0, 0.0, -4.5}, 1.0, Vec3{0.90, 0.25, 0.20}, 0.35},
	{Vec3{-2.1, -0.2, -5.2}, 0.8, Vec3{0.20, 0.85, 0.30}, 0.25},
	{Vec3{2.0, 0.1, -5.0}, 0.9, Vec3{0.20, 0.45, 0.95}, 0.45},
	{Vec3{-0.8, 1.2, -6.2}, 0.7, Vec3{0.95, 0.85, 0.20}, 0.30},
	{Vec3{1.1, -0.4, -3.2}, 0.45, Vec3{0.85, 0.30, 0.90}, 0.50},
	{Vec3{-1.2, -0.55, -3.4}, 0.35, Vec3{0.25, 0.90, 0.90}, 0.40},
}

func intersectScene(ro, rd Vec3) (hit bool, bestT float64, outN Vec3, outCol Vec3, outRefl float64) {
	bestT = 1e30

	for i := 0; i < 6; i++ {
		sp := spheres[i]
		oc := vsub(ro, sp.center)
		b := vdot(oc, rd)
		c := vdot(oc, oc) - sp.radius*sp.radius
		disc := b*b - c
		if disc > 0.0 {
			s := math.Sqrt(disc)
			t := -b - s
			if t < 1e-4 {
				t = -b + s
			}
			if t > 1e-4 && t < bestT {
				bestT = t
				p := vadd(ro, vmul(rd, t))
				outN = vmul(vsub(p, sp.center), 1.0/sp.radius)
				outCol = sp.color
				outRefl = sp.refl
				hit = true
			}
		}
	}

	if rd.y < -1e-6 || rd.y > 1e-6 {
		t := (-1.0 - ro.y) / rd.y
		if t > 1e-4 && t < bestT {
			bestT = t
			p := vadd(ro, vmul(rd, t))
			cx := int(math.Floor(p.x * 1.5))
			cz := int(math.Floor(p.z * 1.5))
			chk := (cx + cz) & 1
			outN = Vec3{0.0, 1.0, 0.0}
			if chk != 0 {
				outCol = Vec3{0.85, 0.85, 0.85}
			} else {
				outCol = Vec3{0.20, 0.22, 0.26}
			}
			outRefl = 0.20
			hit = true
		}
	}

	return hit, bestT, outN, outCol, outRefl
}

func inShadow(p, ldir Vec3, maxD float64) bool {
	for i := 0; i < 6; i++ {
		sp := spheres[i]
		oc := vsub(p, sp.center)
		b := vdot(oc, ldir)
		c := vdot(oc, oc) - sp.radius*sp.radius
		disc := b*b - c
		if disc > 0.0 {
			s := math.Sqrt(disc)
			t := -b - s
			if t > 1e-4 && t < maxD {
				return true
			}
		}
	}
	return false
}

func traceRay(ro, rd Vec3) Vec3 {
	lightPos := Vec3{4.0, 6.0, -1.0}
	accum := Vec3{0.0, 0.0, 0.0}
	weight := 1.0

	for bounce := 0; bounce < 4; bounce++ {
		hit, t, n, col, refl := intersectScene(ro, rd)
		if !hit {
			sky := 0.5 * (rd.y + 1.0)
			bg := Vec3{0.15 + 0.35*sky, 0.25 + 0.45*sky, 0.45 + 0.50*sky}
			accum = vadd(accum, vmul(bg, weight))
			break
		}

		p := vadd(ro, vmul(rd, t))
		toL := vsub(lightPos, p)
		ldist := math.Sqrt(vdot(toL, toL))
		ldir := vmul(toL, 1.0/ldist)

		diff := 0.0
		spec := 0.0
		if !inShadow(vadd(p, vmul(n, 1e-4)), ldir, ldist) {
			ndl := vdot(n, ldir)
			if ndl > 0.0 {
				diff = ndl
				hvec := vnorm(vsub(ldir, rd))
				ndh := vdot(n, hvec)
				if ndh > 0.0 {
					p2 := ndh * ndh
					p4 := p2 * p2
					p8 := p4 * p4
					p16 := p8 * p8
					spec = p16 * p16 * 0.6
				}
			}
		}

		shade := 0.14 + 0.86*diff
		localC := Vec3{
			col.x*shade + spec,
			col.y*shade + spec,
			col.z*shade + spec,
		}
		accum = vadd(accum, vmul(localC, weight*(1.0-refl)))
		weight *= refl
		if weight < 0.01 {
			break
		}

		rdn := vdot(rd, n)
		rd = vnorm(vsub(rd, vmul(n, 2.0*rdn)))
		ro = vadd(p, vmul(n, 1e-4))
	}
	return accum
}

func main() {
	rowR := make([]float64, height)
	rowG := make([]float64, height)
	rowB := make([]float64, height)

	var wg sync.WaitGroup
	wg.Add(numThreads)
	cam := Vec3{0.0, 0.35, 1.2}
	invAA := 1.0 / float64(aa*aa)

	for t := 0; t < numThreads; t++ {
		go func(tid int) {
			defer wg.Done()
			for y := tid; y < height; y += numThreads {
				rr, rg, rb := 0.0, 0.0, 0.0
				for x := 0; x < width; x++ {
					pr, pg, pb := 0.0, 0.0, 0.0
					for sy := 0; sy < aa; sy++ {
						v := 1.0 - 2.0*(float64(y)+(float64(sy)+0.5)/float64(aa))/float64(height)
						for sx := 0; sx < aa; sx++ {
							u := 2.0*(float64(x)+(float64(sx)+0.5)/float64(aa))/float64(width) - 1.0
							rd := vnorm(Vec3{u, v, -1.6})
							c := traceRay(cam, rd)
							if c.x > 1.0 {
								pr += 1.0
							} else if c.x > 0.0 {
								pr += c.x
							}
							if c.y > 1.0 {
								pg += 1.0
							} else if c.y > 0.0 {
								pg += c.y
							}
							if c.z > 1.0 {
								pb += 1.0
							} else if c.z > 0.0 {
								pb += c.z
							}
						}
					}
					rr += pr * invAA
					rg += pg * invAA
					rb += pb * invAA
				}
				rowR[y] = rr
				rowG[y] = rg
				rowB[y] = rb
			}
		}(t)
	}
	wg.Wait()

	sumR, sumG, sumB := 0.0, 0.0, 0.0
	for y := 0; y < height; y++ {
		sumR += rowR[y]
		sumG += rowG[y]
		sumB += rowB[y]
	}

	qr := int64(sumR*100.0 + 0.5)
	qg := int64(sumG*100.0 + 0.5)
	qb := int64(sumB*100.0 + 0.5)
	fmt.Printf("RESULT=%d:%d:%d\n", qr, qg, qb)
}
