package main

import "fmt"

const (
	numNodes = 200000
	deg      = 6
	numEdges = numNodes * deg
	infDist  = uint64(0x3fffffffffffffff)
)

func splitmix64(state *uint64) uint64 {
	*state += 0x9e3779b97f4a7c15
	z := *state
	z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9
	z = (z ^ (z >> 27)) * 0x94d049bb133111eb
	return z ^ (z >> 31)
}

type HeapItem struct {
	dist uint64
	node uint32
}

type MinHeap struct {
	items []HeapItem
}

func (h *MinHeap) push(dist uint64, node uint32) {
	h.items = append(h.items, HeapItem{})
	i := len(h.items) - 1
	items := h.items
	for i > 0 {
		p := (i - 1) >> 1
		if items[p].dist <= dist {
			break
		}
		items[i] = items[p]
		i = p
	}
	items[i] = HeapItem{dist: dist, node: node}
}

func (h *MinHeap) pop() HeapItem {
	items := h.items
	top := items[0]
	n := len(items) - 1
	if n > 0 {
		last := items[n]
		i := 0
		for {
			l := (i << 1) + 1
			if l >= n {
				break
			}
			r := l + 1
			c := l
			if r < n && items[r].dist < items[l].dist {
				c = r
			}
			if last.dist <= items[c].dist {
				break
			}
			items[i] = items[c]
			i = c
		}
		items[i] = last
	}
	h.items = items[:n]
	return top
}

func main() {
	to := make([]uint32, numEdges)
	wt := make([]uint32, numEdges)
	dist := make([]uint64, numNodes)

	var rng uint64 = 0x123456789abcdef0
	for u := uint32(0); u < numNodes; u++ {
		base := int(u) * deg
		if u+1 < numNodes {
			to[base] = u + 1
		} else {
			to[base] = 0
		}
		wt[base] = uint32((splitmix64(&rng) % 997) + 1)
		for k := 1; k < deg; k++ {
			r1 := splitmix64(&rng)
			r2 := splitmix64(&rng)
			to[base+k] = uint32(r1 % numNodes)
			wt[base+k] = uint32((r2 % 997) + 1)
		}
	}

	heap := MinHeap{items: make([]HeapItem, 0, 1024)}
	var checksum uint64
	var maxDist uint64

	for src := uint32(0); src < 3; src++ {
		for i := 0; i < numNodes; i++ {
			dist[i] = infDist
		}
		heap.items = heap.items[:0]
		dist[src] = 0
		heap.push(0, src)

		for len(heap.items) > 0 {
			cur := heap.pop()
			if cur.dist > dist[cur.node] {
				continue
			}
			base := int(cur.node) * deg
			for k := 0; k < deg; k++ {
				v := to[base+k]
				nd := cur.dist + uint64(wt[base+k])
				if nd < dist[v] {
					dist[v] = nd
					heap.push(nd, v)
				}
			}
		}

		for i := 0; i < numNodes; i++ {
			d := dist[i]
			checksum += d
			if d > maxDist {
				maxDist = d
			}
		}
	}

	fmt.Printf("RESULT=%d %d\n", checksum, maxDist)
}
