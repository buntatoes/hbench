package main

import "fmt"

const (
	opChar  = 0
	opRange = 1
	opAny   = 2
	opSplit = 3
	opJmp   = 4
	opMatch = 5
)

type Inst struct {
	op uint8
	c1 uint8
	c2 uint8
	x  uint16
	y  uint16
}

// Pattern: .*(err|warn)[0-9]+:[a-z]+(dx|vk)[0-9a-f]+
var prog = [29]Inst{
	// 0..2: .*
	{opSplit, 0, 0, 3, 1},
	{opAny, 0, 0, 0, 0},
	{opJmp, 0, 0, 0, 0},
	// 3..12: (err|warn)
	{opSplit, 0, 0, 4, 8},
	{opChar, 'e', 0, 0, 0},
	{opChar, 'r', 0, 0, 0},
	{opChar, 'r', 0, 0, 0},
	{opJmp, 0, 0, 12, 0},
	{opChar, 'w', 0, 0, 0},
	{opChar, 'a', 0, 0, 0},
	{opChar, 'r', 0, 0, 0},
	{opChar, 'n', 0, 0, 0},
	// 12..13: [0-9]+
	{opRange, '0', '9', 0, 0},
	{opSplit, 0, 0, 12, 14},
	// 14: ':'
	{opChar, ':', 0, 0, 0},
	// 15..16: [a-z]+
	{opRange, 'a', 'z', 0, 0},
	{opSplit, 0, 0, 15, 17},
	// 17..22: (dx|vk)
	{opSplit, 0, 0, 18, 21},
	{opChar, 'd', 0, 0, 0},
	{opChar, 'x', 0, 0, 0},
	{opJmp, 0, 0, 23, 0},
	{opChar, 'v', 0, 0, 0},
	{opChar, 'k', 0, 0, 0},
	// 23..26: ([0-9]|[a-f])+
	{opSplit, 0, 0, 24, 26},
	{opRange, '0', '9', 0, 0},
	{opJmp, 0, 0, 27, 0},
	{opRange, 'a', 'f', 0, 0},
	{opSplit, 0, 0, 23, 28},
	// 28: MATCH
	{opMatch, 0, 0, 0, 0},
}

const (
	numStates = 29
	numLines  = 400000
	lineLen   = 64
)

func addState(list *[numStates]uint16, listLen *uint32, visited *[numStates]uint32, gen uint32, pc uint16) {
	var stack [64]uint16
	sp := 0
	stack[sp] = pc
	sp++
	for sp > 0 {
		sp--
		s := stack[sp]
		if visited[s] == gen {
			continue
		}
		visited[s] = gen
		inst := prog[s]
		if inst.op == opSplit {
			stack[sp] = inst.y
			sp++
			stack[sp] = inst.x
			sp++
		} else if inst.op == opJmp {
			stack[sp] = inst.x
			sp++
		} else {
			list[*listLen] = s
			*listLen++
		}
	}
}

func nfaMatch(line *[lineLen]byte, visited *[numStates]uint32, genIO *uint32) bool {
	var cur [numStates]uint16
	var nxt [numStates]uint16
	var curLen uint32
	*genIO++
	gen := *genIO
	addState(&cur, &curLen, visited, gen, 0)

	for i := 0; i < lineLen; i++ {
		ch := line[i]
		var nxtLen uint32
		*genIO++
		gen = *genIO
		for k := uint32(0); k < curLen; k++ {
			s := cur[k]
			inst := prog[s]
			switch inst.op {
			case opMatch:
				return true
			case opChar:
				if ch == inst.c1 {
					addState(&nxt, &nxtLen, visited, gen, s+1)
				}
			case opRange:
				if ch >= inst.c1 && ch <= inst.c2 {
					addState(&nxt, &nxtLen, visited, gen, s+1)
				}
			case opAny:
				addState(&nxt, &nxtLen, visited, gen, s+1)
			}
		}
		curLen = nxtLen
		for k := uint32(0); k < curLen; k++ {
			cur[k] = nxt[k]
		}
		if curLen == 0 {
			return false
		}
	}

	for k := uint32(0); k < curLen; k++ {
		if prog[cur[k]].op == opMatch {
			return true
		}
	}
	return false
}

func splitmix64(st *uint64) uint64 {
	*st += 0x9E3779B97F4A7C15
	z := *st
	z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9
	z = (z ^ (z >> 27)) * 0x94D049BB133111EB
	return z ^ (z >> 31)
}

func main() {
	var line [lineLen]byte
	var visited [numStates]uint32
	var gen uint32
	var rng uint64 = 0xCAFEBABE12345678
	var matches uint64
	var checksum uint64 = 14695981039346656037

	const hex = "0123456789abcdef"

	for idx := uint32(0); idx < numLines; idx++ {
		r0 := splitmix64(&rng)
		r1 := splitmix64(&rng)
		for i := uint32(0); i < lineLen; i++ {
			line[i] = byte('a' + ((r0 + uint64(i)*7 + uint64(idx)) % 26))
		}

		pos := uint32(r0 & 31)
		kind := uint32((r0 >> 8) & 7)
		if kind < 5 {
			if (kind & 1) == 0 {
				line[pos] = 'e'
				line[pos+1] = 'r'
				line[pos+2] = 'r'
				pos += 3
			} else {
				line[pos] = 'w'
				line[pos+1] = 'a'
				line[pos+2] = 'r'
				line[pos+3] = 'n'
				pos += 4
			}
			line[pos] = byte('0' + (r1 % 10))
			pos++
			line[pos] = byte('0' + ((r1 >> 4) % 10))
			pos++
			if kind == 4 {
				line[pos] = '_'
			} else {
				line[pos] = ':'
			}
			pos++
			line[pos] = 's'
			line[pos+1] = 'h'
			line[pos+2] = 'd'
			pos += 3
			switch r1 & 3 {
			case 0:
				line[pos] = 'd'
				line[pos+1] = 'x'
			case 1:
				line[pos] = 'v'
				line[pos+1] = 'k'
			default:
				line[pos] = 'g'
				line[pos+1] = 'l'
			}
			pos += 2
			line[pos] = hex[(r1>>8)&15]
			pos++
			line[pos] = hex[(r1>>12)&15]
			pos++
		}

		if nfaMatch(&line, &visited, &gen) {
			matches++
			checksum = (checksum ^ uint64(idx)) * 1099511628211
		}
	}

	fmt.Printf("RESULT=%d:%d\n", matches, checksum)
}
