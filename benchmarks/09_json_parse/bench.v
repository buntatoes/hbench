module main

struct Parser {
	buf &u8
	len u64
mut:
	pos        u64
	obj_count  i64
	str_bytes  i64
	int_sum    i64
	dec_sum    i64
	true_count i64
}

fn (mut p Parser) skip_ws() {
	unsafe {
		for p.pos < p.len {
			c := p.buf[p.pos]
			if c == ` ` || c == `\n` || c == `\r` || c == `\t` {
				p.pos++
			} else {
				break
			}
		}
	}
}

fn (mut p Parser) parse_string() {
	unsafe {
		p.pos++
		for p.pos < p.len {
			c := p.buf[p.pos]
			p.pos++
			if c == `"` {
				return
			}
			if c == `\\` && p.pos < p.len {
				p.pos++
				p.str_bytes++
			} else {
				p.str_bytes++
			}
		}
	}
}

fn (mut p Parser) parse_object() {
	unsafe {
		p.obj_count++
		p.pos++
		p.skip_ws()
		if p.pos < p.len && p.buf[p.pos] == `}` {
			p.pos++
			return
		}
		for p.pos < p.len {
			p.skip_ws()
			p.parse_string()
			p.skip_ws()
			if p.pos < p.len && p.buf[p.pos] == `:` {
				p.pos++
			}
			p.parse_value()
			p.skip_ws()
			if p.pos < p.len && p.buf[p.pos] == `,` {
				p.pos++
			} else if p.pos < p.len && p.buf[p.pos] == `}` {
				p.pos++
				return
			} else {
				return
			}
		}
	}
}

fn (mut p Parser) parse_array() {
	unsafe {
		p.pos++
		p.skip_ws()
		if p.pos < p.len && p.buf[p.pos] == `]` {
			p.pos++
			return
		}
		for p.pos < p.len {
			p.parse_value()
			p.skip_ws()
			if p.pos < p.len && p.buf[p.pos] == `,` {
				p.pos++
			} else if p.pos < p.len && p.buf[p.pos] == `]` {
				p.pos++
				return
			} else {
				return
			}
		}
	}
}

fn (mut p Parser) parse_number() {
	unsafe {
		mut sign := i64(1)
		if p.pos < p.len && p.buf[p.pos] == `-` {
			sign = -1
			p.pos++
		}
		mut iv := i64(0)
		for p.pos < p.len {
			c := p.buf[p.pos]
			if c >= `0` && c <= `9` {
				iv = iv * 10 + i64(c - `0`)
				p.pos++
			} else {
				break
			}
		}
		if p.pos < p.len && p.buf[p.pos] == `.` {
			p.pos++
			mut frac := i64(0)
			mut digits := 0
			for p.pos < p.len {
				c := p.buf[p.pos]
				if c >= `0` && c <= `9` {
					if digits < 2 {
						frac = frac * 10 + i64(c - `0`)
						digits++
					}
					p.pos++
				} else {
					break
				}
			}
			for digits < 2 {
				frac *= 10
				digits++
			}
			p.dec_sum += sign * (iv * 100 + frac)
		} else {
			p.int_sum += sign * iv
		}
	}
}

fn (mut p Parser) parse_value() {
	unsafe {
		p.skip_ws()
		if p.pos >= p.len {
			return
		}
		c := p.buf[p.pos]
		if c == `{` {
			p.parse_object()
		} else if c == `[` {
			p.parse_array()
		} else if c == `"` {
			p.parse_string()
		} else if c == `t` {
			p.true_count++
			p.pos += 4
		} else if c == `f` {
			p.pos += 5
		} else if c == `n` {
			p.pos += 4
		} else {
			p.parse_number()
		}
	}
}

fn append_str(dst &u8, pos_in u64, s string) u64 {
	mut pos := pos_in
	unsafe {
		for i := 0; i < s.len; i++ {
			dst[pos] = s[i]
			pos++
		}
	}
	return pos
}

fn append_i64(dst &u8, pos_in u64, v_in i64) u64 {
	mut pos := pos_in
	mut v := v_in
	unsafe {
		if v < 0 {
			dst[pos] = `-`
			pos++
			v = -v
		}
		mut tmp := [32]u8{}
		mut n := 0
		if v == 0 {
			tmp[n] = `0`
			n++
		} else {
			for v > 0 {
				tmp[n] = u8(`0` + (v % 10))
				n++
				v /= 10
			}
		}
		for n > 0 {
			n--
			dst[pos] = tmp[n]
			pos++
		}
	}
	return pos
}

fn main() {
	count := i64(100_000)
	cap := u64(count) * 128 + 64
	mut buf := []u8{len: int(cap)}
	unsafe {
		bp := &u8(buf.data)
		mut pos := u64(0)
		bp[pos] = u8(`[`)
		pos++
		for i := i64(0); i < count; i++ {
			if i > 0 {
				bp[pos] = u8(`,`)
				pos++
			}
			pos = append_str(bp, pos, '{"id":')
			pos = append_i64(bp, pos, i)
			pos = append_str(bp, pos, if i % 3 != 0 {
				',"active":true,"score":'
			} else {
				',"active":false,"score":'
			})
			pos = append_i64(bp, pos, (i * 17) % 1000)
			bp[pos] = u8(`.`)
			pos++
			frac := (i * 31) % 100
			if frac < 10 {
				bp[pos] = u8(`0`)
				pos++
			}
			pos = append_i64(bp, pos, frac)
			pos = append_str(bp, pos, if (i & 1) == 0 {
				',"tags":["alpha",'
			} else {
				',"tags":["gamma",'
			})
			pos = append_str(bp, pos, if (i & 2) == 0 {
				'"beta"],"meta":{"x":'
			} else {
				'"delta"],"meta":{"x":'
			})
			pos = append_i64(bp, pos, (i * 13) % 500)
			pos = append_str(bp, pos, ',"y":')
			pos = append_i64(bp, pos, -((i * 7) % 500))
			pos = append_str(bp, pos, '}}')
		}
		bp[pos] = u8(`]`)
		pos++

		mut p := Parser{
			buf: bp
			len: pos
		}
		p.parse_value()
		println('RESULT=${p.obj_count}:${p.str_bytes}:${p.int_sum}:${p.dec_sum}:${p.true_count}')
	}
}
