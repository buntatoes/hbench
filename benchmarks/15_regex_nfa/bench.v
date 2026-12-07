module main

const op_char = u8(0)
const op_range = u8(1)
const op_any = u8(2)
const op_split = u8(3)
const op_jmp = u8(4)
const op_match = u8(5)

struct Inst {
	op u8
	c1 u8
	c2 u8
	x  u16
	y  u16
}

const prog = [
	Inst{op_split, 0, 0, 3, 1},
	Inst{op_any, 0, 0, 0, 0},
	Inst{op_jmp, 0, 0, 0, 0},
	Inst{op_split, 0, 0, 4, 8},
	Inst{op_char, `e`, 0, 0, 0},
	Inst{op_char, `r`, 0, 0, 0},
	Inst{op_char, `r`, 0, 0, 0},
	Inst{op_jmp, 0, 0, 12, 0},
	Inst{op_char, `w`, 0, 0, 0},
	Inst{op_char, `a`, 0, 0, 0},
	Inst{op_char, `r`, 0, 0, 0},
	Inst{op_char, `n`, 0, 0, 0},
	Inst{op_range, `0`, `9`, 0, 0},
	Inst{op_split, 0, 0, 12, 14},
	Inst{op_char, `:`, 0, 0, 0},
	Inst{op_range, `a`, `z`, 0, 0},
	Inst{op_split, 0, 0, 15, 17},
	Inst{op_split, 0, 0, 18, 21},
	Inst{op_char, `d`, 0, 0, 0},
	Inst{op_char, `x`, 0, 0, 0},
	Inst{op_jmp, 0, 0, 23, 0},
	Inst{op_char, `v`, 0, 0, 0},
	Inst{op_char, `k`, 0, 0, 0},
	Inst{op_split, 0, 0, 24, 26},
	Inst{op_range, `0`, `9`, 0, 0},
	Inst{op_jmp, 0, 0, 27, 0},
	Inst{op_range, `a`, `f`, 0, 0},
	Inst{op_split, 0, 0, 23, 28},
	Inst{op_match, 0, 0, 0, 0},
]!

const num_states = 29
const num_lines = u32(400000)
const line_len = 64

@[direct_array_access]
fn add_state(mut list [29]u16, mut length &u32, mut visited [29]u32, gen u32, pc u16) ([29]u16, [29]u32) {
	mut stack := [64]u16{}
	mut sp := u32(0)
	stack[sp] = pc
	sp++
	for sp > 0 {
		sp--
		s := stack[sp]
		if visited[s] == gen {
			continue
		}
		visited[s] = gen
		op := prog[s].op
		if op == op_split {
			stack[sp] = prog[s].y
			sp++
			stack[sp] = prog[s].x
			sp++
		} else if op == op_jmp {
			stack[sp] = prog[s].x
			sp++
		} else {
			unsafe {
				list[*length] = s
				*length = *length + 1
			}
		}
	}
	return list, visited
}

@[direct_array_access]
fn nfa_match(line [64]u8, mut visited &u32, mut gen_io &u32) bool {
	mut cur := [29]u16{}
	mut nxt := [29]u16{}
	mut stack := [64]u16{}
	mut cur_len := u32(0)

	unsafe {
		*gen_io = *gen_io + 1
		mut gen := *gen_io
		mut sp := u32(0)
		stack[0] = 0
		sp = 1
		for sp > 0 {
			sp--
			s := stack[sp]
			if visited[s] == gen {
				continue
			}
			visited[s] = gen
			op := prog[s].op
			if op == op_split {
				stack[sp] = prog[s].y
				sp++
				stack[sp] = prog[s].x
				sp++
			} else if op == op_jmp {
				stack[sp] = prog[s].x
				sp++
			} else {
				cur[cur_len] = s
				cur_len++
			}
		}

		for i := 0; i < line_len; i++ {
			ch := line[i]
			mut nxt_len := u32(0)
			*gen_io = *gen_io + 1
			gen = *gen_io
			for k := u32(0); k < cur_len; k++ {
				s := cur[k]
				op := prog[s].op
				if op == op_match {
					return true
				}
				mut advance := false
				if op == op_char {
					advance = ch == prog[s].c1
				} else if op == op_range {
					advance = ch >= prog[s].c1 && ch <= prog[s].c2
				} else if op == op_any {
					advance = true
				}
				if advance {
					stack[0] = s + 1
					sp = 1
					for sp > 0 {
						sp--
						ns := stack[sp]
						if visited[ns] == gen {
							continue
						}
						visited[ns] = gen
						nop := prog[ns].op
						if nop == op_split {
							stack[sp] = prog[ns].y
							sp++
							stack[sp] = prog[ns].x
							sp++
						} else if nop == op_jmp {
							stack[sp] = prog[ns].x
							sp++
						} else {
							nxt[nxt_len] = ns
							nxt_len++
						}
					}
				}
			}
			cur_len = nxt_len
			for k := u32(0); k < cur_len; k++ {
				cur[k] = nxt[k]
			}
			if cur_len == 0 {
				return false
			}
		}

		for k := u32(0); k < cur_len; k++ {
			if prog[cur[k]].op == op_match {
				return true
			}
		}
		return false
	}
}

@[inline]
fn splitmix64(mut st &u64) u64 {
	unsafe {
		s := *st + u64(0x9E3779B97F4A7C15)
		*st = s
		mut z := s
		z = (z ^ (z >> 30)) * u64(0xBF58476D1CE4E5B9)
		z = (z ^ (z >> 27)) * u64(0x94D049BB133111EB)
		return z ^ (z >> 31)
	}
}

fn main() {
	mut line := [64]u8{}
	mut vis_arr := []u32{len: num_states}
	mut gen := u32(0)
	mut rng := u64(0xCAFEBABE12345678)
	mut matches := u64(0)
	mut checksum := u64(14695981039346656037)
	hex := '0123456789abcdef'

	unsafe {
		mut visited := &u32(vis_arr.data)
		for idx := u32(0); idx < num_lines; idx++ {
			r0 := splitmix64(mut &rng)
			r1 := splitmix64(mut &rng)
			for i := u32(0); i < u32(line_len); i++ {
				line[i] = u8(`a` + ((r0 + u64(i) * 7 + u64(idx)) % 26))
			}

			mut pos := u32(r0 & 31)
			kind := u32((r0 >> 8) & 7)
			if kind < 5 {
				if (kind & 1) == 0 {
					line[pos] = `e`; pos++
					line[pos] = `r`; pos++
					line[pos] = `r`; pos++
				} else {
					line[pos] = `w`; pos++
					line[pos] = `a`; pos++
					line[pos] = `r`; pos++
					line[pos] = `n`; pos++
				}
				line[pos] = u8(`0` + (r1 % 10)); pos++
				line[pos] = u8(`0` + ((r1 >> 4) % 10)); pos++
				line[pos] = if kind == 4 { `_` } else { `:` }; pos++
				line[pos] = `s`; pos++
				line[pos] = `h`; pos++
				line[pos] = `d`; pos++
				if (r1 & 3) == 0 {
					line[pos] = `d`; pos++
					line[pos] = `x`; pos++
				} else if (r1 & 3) == 1 {
					line[pos] = `v`; pos++
					line[pos] = `k`; pos++
				} else {
					line[pos] = `g`; pos++
					line[pos] = `l`; pos++
				}
				line[pos] = hex[int((r1 >> 8) & 15)]; pos++
				line[pos] = hex[int((r1 >> 12) & 15)]; pos++
			}

			if nfa_match(line, mut visited, mut &gen) {
				matches++
				checksum = (checksum ^ u64(idx)) * u64(1099511628211)
			}
		}
	}
	println('RESULT=${matches}:${checksum}')
}
