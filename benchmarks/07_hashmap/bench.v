module main

@[inline]
fn mix64(x_in u64) u64 {
	mut x := x_in + u64(0x9E3779B97F4A7C15)
	x = (x ^ (x >> 30)) * u64(0xBF58476D1CE4E5B9)
	x = (x ^ (x >> 27)) * u64(0x94D049BB133111EB)
	return x ^ (x >> 31)
}

struct HashMap {
mut:
	keys   []u64
	vals   []u64
	states []u8
	cap    u64
	count  u64
	used   u64
}

fn (mut m HashMap) alloc_table(new_cap u64) {
	m.keys = []u64{len: int(new_cap)}
	m.vals = []u64{len: int(new_cap)}
	m.states = []u8{len: int(new_cap)}
	m.cap = new_cap
	m.count = 0
	m.used = 0
}

fn (mut m HashMap) rehash(new_cap u64) {
	ok := m.keys
	ov := m.vals
	os := m.states
	ocap := m.cap
	m.alloc_table(new_cap)
	unsafe {
		okp := &u64(ok.data)
		ovp := &u64(ov.data)
		osp := &u8(os.data)
		for i := u64(0); i < ocap; i++ {
			if osp[i] == 1 {
				m.put(okp[i], ovp[i])
			}
		}
	}
}

@[direct_array_access]
fn (mut m HashMap) put(key u64, val u64) {
	if (m.used + 1) * 10 >= m.cap * 7 {
		next_cap := if m.count * 2 < m.cap { m.cap } else { m.cap * 2 }
		m.rehash(next_cap)
	}
	mask := m.cap - 1
	mut idx := u64(mix64(key)) & mask
	mut first_tomb := i64(-1)
	unsafe {
		kp := &u64(m.keys.data)
		vp := &u64(m.vals.data)
		sp := &u8(m.states.data)
		for {
			st := sp[idx]
			if st == 0 {
				target := if first_tomb >= 0 { u64(first_tomb) } else { idx }
				if first_tomb < 0 {
					m.used++
				}
				kp[target] = key
				vp[target] = val
				sp[target] = 1
				m.count++
				return
			}
			if st == 1 && kp[idx] == key {
				vp[idx] = val
				return
			}
			if st == 2 && first_tomb < 0 {
				first_tomb = i64(idx)
			}
			idx = (idx + 1) & mask
		}
	}
}

@[direct_array_access]
fn (m &HashMap) get(key u64) (bool, u64) {
	mask := m.cap - 1
	mut idx := u64(mix64(key)) & mask
	unsafe {
		kp := &u64(m.keys.data)
		vp := &u64(m.vals.data)
		sp := &u8(m.states.data)
		for {
			st := sp[idx]
			if st == 0 {
				return false, 0
			}
			if st == 1 && kp[idx] == key {
				return true, vp[idx]
			}
			idx = (idx + 1) & mask
		}
	}
	return false, 0
}

@[direct_array_access]
fn (mut m HashMap) del(key u64) bool {
	mask := m.cap - 1
	mut idx := u64(mix64(key)) & mask
	unsafe {
		kp := &u64(m.keys.data)
		sp := &u8(m.states.data)
		for {
			st := sp[idx]
			if st == 0 {
				return false
			}
			if st == 1 && kp[idx] == key {
				sp[idx] = 2
				m.count--
				return true
			}
			idx = (idx + 1) & mask
		}
	}
	return false
}

fn main() {
	mut m := HashMap{}
	m.alloc_table(16)

	for i := u64(0); i < 1_500_000; i++ {
		m.put(mix64(i + 1), i * 3 + 7)
	}
	for i := u64(0); i < 500_000; i++ {
		m.del(mix64(i + 1))
	}
	for i := u64(1_500_000); i < 2_000_000; i++ {
		m.put(mix64(i + 1), i * 3 + 7)
	}

	mut found := u64(0)
	mut vsum := u64(0)
	for i := u64(0); i < 2_000_000; i++ {
		ok, v := m.get(mix64(i + 1))
		if ok {
			found++
			vsum += v
		}
	}

	println('RESULT=${m.count}:${found}:${vsum}')
}
