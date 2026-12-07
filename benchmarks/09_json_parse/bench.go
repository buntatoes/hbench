package main

import "fmt"

type Parser struct {
	buf       []byte
	pos       int
	objCount  int64
	strBytes  int64
	intSum    int64
	decSum    int64
	trueCount int64
}

func (p *Parser) skipWs() {
	for p.pos < len(p.buf) {
		c := p.buf[p.pos]
		if c == ' ' || c == '\n' || c == '\r' || c == '\t' {
			p.pos++
		} else {
			break
		}
	}
}

func (p *Parser) parseString() {
	p.pos++
	for p.pos < len(p.buf) {
		c := p.buf[p.pos]
		p.pos++
		if c == '"' {
			return
		}
		if c == '\\' && p.pos < len(p.buf) {
			p.pos++
			p.strBytes++
		} else {
			p.strBytes++
		}
	}
}

func (p *Parser) parseObject() {
	p.objCount++
	p.pos++
	p.skipWs()
	if p.pos < len(p.buf) && p.buf[p.pos] == '}' {
		p.pos++
		return
	}
	for p.pos < len(p.buf) {
		p.skipWs()
		p.parseString()
		p.skipWs()
		if p.pos < len(p.buf) && p.buf[p.pos] == ':' {
			p.pos++
		}
		p.parseValue()
		p.skipWs()
		if p.pos < len(p.buf) && p.buf[p.pos] == ',' {
			p.pos++
		} else if p.pos < len(p.buf) && p.buf[p.pos] == '}' {
			p.pos++
			return
		} else {
			return
		}
	}
}

func (p *Parser) parseArray() {
	p.pos++
	p.skipWs()
	if p.pos < len(p.buf) && p.buf[p.pos] == ']' {
		p.pos++
		return
	}
	for p.pos < len(p.buf) {
		p.parseValue()
		p.skipWs()
		if p.pos < len(p.buf) && p.buf[p.pos] == ',' {
			p.pos++
		} else if p.pos < len(p.buf) && p.buf[p.pos] == ']' {
			p.pos++
			return
		} else {
			return
		}
	}
}

func (p *Parser) parseNumber() {
	var sign int64 = 1
	if p.pos < len(p.buf) && p.buf[p.pos] == '-' {
		sign = -1
		p.pos++
	}
	var iv int64
	for p.pos < len(p.buf) {
		c := p.buf[p.pos]
		if c >= '0' && c <= '9' {
			iv = iv*10 + int64(c-'0')
			p.pos++
		} else {
			break
		}
	}
	if p.pos < len(p.buf) && p.buf[p.pos] == '.' {
		p.pos++
		var frac int64
		digits := 0
		for p.pos < len(p.buf) {
			c := p.buf[p.pos]
			if c >= '0' && c <= '9' {
				if digits < 2 {
					frac = frac*10 + int64(c-'0')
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
		p.decSum += sign * (iv*100 + frac)
	} else {
		p.intSum += sign * iv
	}
}

func (p *Parser) parseValue() {
	p.skipWs()
	if p.pos >= len(p.buf) {
		return
	}
	c := p.buf[p.pos]
	switch c {
	case '{':
		p.parseObject()
	case '[':
		p.parseArray()
	case '"':
		p.parseString()
	case 't':
		p.trueCount++
		p.pos += 4
	case 'f':
		p.pos += 5
	case 'n':
		p.pos += 4
	default:
		p.parseNumber()
	}
}

func appendStr(dst []byte, pos int, s string) int {
	n := copy(dst[pos:], s)
	return pos + n
}

func appendI64(dst []byte, pos int, v int64) int {
	if v < 0 {
		dst[pos] = '-'
		pos++
		v = -v
	}
	var tmp [32]byte
	n := 0
	if v == 0 {
		tmp[n] = '0'
		n++
	} else {
		for v > 0 {
			tmp[n] = byte('0' + (v % 10))
			n++
			v /= 10
		}
	}
	for n > 0 {
		n--
		dst[pos] = tmp[n]
		pos++
	}
	return pos
}

func main() {
	const count int64 = 100000
	buf := make([]byte, int(count)*128+64)

	pos := 0
	buf[pos] = '['
	pos++
	for i := int64(0); i < count; i++ {
		if i > 0 {
			buf[pos] = ','
			pos++
		}
		pos = appendStr(buf, pos, "{\"id\":")
		pos = appendI64(buf, pos, i)
		if i%3 != 0 {
			pos = appendStr(buf, pos, ",\"active\":true,\"score\":")
		} else {
			pos = appendStr(buf, pos, ",\"active\":false,\"score\":")
		}
		pos = appendI64(buf, pos, (i*17)%1000)
		buf[pos] = '.'
		pos++
		frac := (i * 31) % 100
		if frac < 10 {
			buf[pos] = '0'
			pos++
		}
		pos = appendI64(buf, pos, frac)
		if (i & 1) == 0 {
			pos = appendStr(buf, pos, ",\"tags\":[\"alpha\",")
		} else {
			pos = appendStr(buf, pos, ",\"tags\":[\"gamma\",")
		}
		if (i & 2) == 0 {
			pos = appendStr(buf, pos, "\"beta\"],\"meta\":{\"x\":")
		} else {
			pos = appendStr(buf, pos, "\"delta\"],\"meta\":{\"x\":")
		}
		pos = appendI64(buf, pos, (i*13)%500)
		pos = appendStr(buf, pos, ",\"y\":")
		pos = appendI64(buf, pos, -((i * 7) % 500))
		pos = appendStr(buf, pos, "}}")
	}
	buf[pos] = ']'
	pos++

	p := Parser{buf: buf[:pos]}
	p.parseValue()

	fmt.Printf("RESULT=%d:%d:%d:%d:%d\n", p.objCount, p.strBytes, p.intSum, p.decSum, p.trueCount)
}
