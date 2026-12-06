module main

const num_nodes = 200000
const deg = 6
const num_edges = num_nodes * deg
const inf_dist = u64(0x3fffffffffffffff)

struct HeapItem {
mut:
	dist u64
	node u32
}

@[inline]
fn splitmix64(mut state []u64) u64 {
	state[0] += u64(0x9e3779b97f4a7c15)
	mut z := state[0]
	z = (z ^ (z >> 30)) * u64(0xbf58476d1ce4e5b9)
	z = (z ^ (z >> 27)) * u64(0x94d049bb133111eb)
	return z ^ (z >> 31)
}

fn heap_push(mut h []HeapItem, dist u64, node u32) {
	h << HeapItem{
		dist: dist
		node: node
	}
	mut i := h.len - 1
	for i > 0 {
		p := (i - 1) >> 1
		if h[p].dist <= dist {
			break
		}
		h[i] = h[p]
		i = p
	}
	h[i] = HeapItem{
		dist: dist
		node: node
	}
}

fn heap_pop(mut h []HeapItem) HeapItem {
	top := h[0]
	n := h.len - 1
	last := h[n]
	h.trim(n)
	if n > 0 {
		mut i := 0
		for {
			l := (i << 1) + 1
			if l >= n {
				break
			}
			r := l + 1
			c := if r < n && h[r].dist < h[l].dist { r } else { l }
			if last.dist <= h[c].dist {
				break
			}
			h[i] = h[c]
			i = c
		}
		h[i] = last
	}
	return top
}

fn main() {
	mut to := []u32{len: num_edges}
	mut wt := []u32{len: num_edges}
	mut dist := []u64{len: num_nodes}

	mut rng := [u64(0x123456789abcdef0)]
	for u := 0; u < num_nodes; u++ {
		base := u * deg
		to[base] = if u + 1 < num_nodes { u32(u + 1) } else { u32(0) }
		wt[base] = u32((splitmix64(mut rng) % u64(997)) + u64(1))
		for k := 1; k < deg; k++ {
			r1 := splitmix64(mut rng)
			r2 := splitmix64(mut rng)
			to[base + k] = u32(r1 % u64(num_nodes))
			wt[base + k] = u32((r2 % u64(997)) + u64(1))
		}
	}

	mut heap := []HeapItem{cap: 1024}
	mut checksum := u64(0)
	mut max_dist := u64(0)

	for src := u32(0); src < 3; src++ {
		for i := 0; i < num_nodes; i++ {
			dist[i] = inf_dist
		}
		heap.clear()
		dist[src] = 0
		heap_push(mut heap, 0, src)

		for heap.len > 0 {
			cur := heap_pop(mut heap)
			if cur.dist > dist[cur.node] {
				continue
			}
			base := int(cur.node) * deg
			for k := 0; k < deg; k++ {
				v := to[base + k]
				nd := cur.dist + u64(wt[base + k])
				if nd < dist[v] {
					dist[v] = nd
					heap_push(mut heap, nd, v)
				}
			}
		}

		for i := 0; i < num_nodes; i++ {
			checksum += dist[i]
			if dist[i] > max_dist {
				max_dist = dist[i]
			}
		}
	}

	println('RESULT=${checksum} ${max_dist}')
}
