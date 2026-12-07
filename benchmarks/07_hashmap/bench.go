package main

import "fmt"

type HashMap struct {
	keys   []uint64
	vals   []uint64
	states []byte
	cap    int
	count  int
	used   int
}

func mix64(x uint64) uint64 {
	x += 0x9E3779B97F4A7C15
	x = (x ^ (x >> 30)) * 0xBF58476D1CE4E5B9
	x = (x ^ (x >> 27)) * 0x94D049BB133111EB
	return x ^ (x >> 31)
}

func (m *HashMap) alloc(cap int) {
	m.keys = make([]uint64, cap)
	m.vals = make([]uint64, cap)
	m.states = make([]byte, cap)
	m.cap = cap
	m.count = 0
	m.used = 0
}

func (m *HashMap) rehash(newCap int) {
	ok := m.keys
	ov := m.vals
	os := m.states
	ocap := m.cap
	m.alloc(newCap)
	for i := 0; i < ocap; i++ {
		if os[i] == 1 {
			m.put(ok[i], ov[i])
		}
	}
}

func (m *HashMap) put(key, val uint64) {
	if (m.used+1)*10 >= m.cap*7 {
		nextCap := m.cap * 2
		if m.count*2 < m.cap {
			nextCap = m.cap
		}
		m.rehash(nextCap)
	}
	mask := uint64(m.cap - 1)
	idx := int(mix64(key) & mask)
	firstTomb := -1
	for {
		st := m.states[idx]
		if st == 0 {
			target := idx
			if firstTomb != -1 {
				target = firstTomb
			} else {
				m.used++
			}
			m.keys[target] = key
			m.vals[target] = val
			m.states[target] = 1
			m.count++
			return
		}
		if st == 1 && m.keys[idx] == key {
			m.vals[idx] = val
			return
		}
		if st == 2 && firstTomb == -1 {
			firstTomb = idx
		}
		idx = int((uint64(idx) + 1) & mask)
	}
}

func (m *HashMap) get(key uint64) (uint64, bool) {
	mask := uint64(m.cap - 1)
	idx := int(mix64(key) & mask)
	for {
		st := m.states[idx]
		if st == 0 {
			return 0, false
		}
		if st == 1 && m.keys[idx] == key {
			return m.vals[idx], true
		}
		idx = int((uint64(idx) + 1) & mask)
	}
}

func (m *HashMap) del(key uint64) bool {
	mask := uint64(m.cap - 1)
	idx := int(mix64(key) & mask)
	for {
		st := m.states[idx]
		if st == 0 {
			return false
		}
		if st == 1 && m.keys[idx] == key {
			m.states[idx] = 2
			m.count--
			return true
		}
		idx = int((uint64(idx) + 1) & mask)
	}
}

func main() {
	var m HashMap
	m.alloc(16)

	for i := uint64(0); i < 1500000; i++ {
		m.put(mix64(i+1), i*3+7)
	}
	for i := uint64(0); i < 500000; i++ {
		m.del(mix64(i + 1))
	}
	for i := uint64(1500000); i < 2000000; i++ {
		m.put(mix64(i+1), i*3+7)
	}

	var found uint64
	var vsum uint64
	for i := uint64(0); i < 2000000; i++ {
		if v, ok := m.get(mix64(i + 1)); ok {
			found++
			vsum += v
		}
	}

	fmt.Printf("RESULT=%d:%d:%d\n", m.count, found, vsum)
}
