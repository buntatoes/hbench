module bench;

import std::io;

enum Op : char
{
	CHAR,
	RANGE,
	ANY,
	SPLIT,
	JMP,
	MATCH
}

struct Inst
{
	Op op;
	char c1;
	char c2;
	char pad;
	ushort x;
	ushort y;
}

const usz NUM_STATES = 29;
const uint NUM_LINES = 400_000;
const usz LINE_LEN = 64;

// Pattern: .*(err|warn)[0-9]+:[a-z]+(dx|vk)[0-9a-f]+
const Inst[NUM_STATES] PROG = {
	// 0..2: .*
	{ SPLIT, 0, 0, 0, 3, 1 },
	{ ANY,   0, 0, 0, 0, 0 },
	{ JMP,   0, 0, 0, 0, 0 },
	// 3..12: (err|warn)
	{ SPLIT, 0, 0, 0, 4, 8 },
	{ CHAR,  'e', 0, 0, 0, 0 },
	{ CHAR,  'r', 0, 0, 0, 0 },
	{ CHAR,  'r', 0, 0, 0, 0 },
	{ JMP,   0, 0, 0, 12, 0 },
	{ CHAR,  'w', 0, 0, 0, 0 },
	{ CHAR,  'a', 0, 0, 0, 0 },
	{ CHAR,  'r', 0, 0, 0, 0 },
	{ CHAR,  'n', 0, 0, 0, 0 },
	// 12..13: [0-9]+
	{ RANGE, '0', '9', 0, 0, 0 },
	{ SPLIT, 0, 0, 0, 12, 14 },
	// 14: ':'
	{ CHAR,  ':', 0, 0, 0, 0 },
	// 15..16: [a-z]+
	{ RANGE, 'a', 'z', 0, 0, 0 },
	{ SPLIT, 0, 0, 0, 15, 17 },
	// 17..22: (dx|vk)
	{ SPLIT, 0, 0, 0, 18, 21 },
	{ CHAR,  'd', 0, 0, 0, 0 },
	{ CHAR,  'x', 0, 0, 0, 0 },
	{ JMP,   0, 0, 0, 23, 0 },
	{ CHAR,  'v', 0, 0, 0, 0 },
	{ CHAR,  'k', 0, 0, 0, 0 },
	// 23..26: ([0-9]|[a-f])+
	{ SPLIT, 0, 0, 0, 24, 26 },
	{ RANGE, '0', '9', 0, 0, 0 },
	{ JMP,   0, 0, 0, 27, 0 },
	{ RANGE, 'a', 'f', 0, 0, 0 },
	{ SPLIT, 0, 0, 0, 23, 28 },
	// 28: MATCH
	{ MATCH, 0, 0, 0, 0, 0 }
};

fn void add_state(
	ushort* list, uint* len,
	uint* visited, uint gen,
	ushort pc
) @inline
{
	ushort[64] stack;
	uint sp = 0;
	stack[sp++] = pc;
	while (sp > 0)
	{
		ushort s = stack[--sp];
		if (visited[s] == gen) continue;
		visited[s] = gen;
		Op op = PROG[s].op;
		if (op == SPLIT)
		{
			stack[sp++] = PROG[s].y;
			stack[sp++] = PROG[s].x;
		}
		else if (op == JMP)
		{
			stack[sp++] = PROG[s].x;
		}
		else
		{
			list[(*len)++] = s;
		}
	}
}

fn bool nfa_match(char* line, usz len, uint* visited, uint* gen_io)
{
	ushort[NUM_STATES] cur;
	ushort[NUM_STATES] nxt;
	uint cur_len = 0;
	uint gen = ++(*gen_io);
	add_state(&cur[0], &cur_len, visited, gen, 0);

	for (usz i = 0; i < len; i++)
	{
		char ch = line[i];
		uint nxt_len = 0;
		gen = ++(*gen_io);
		for (uint k = 0; k < cur_len; k++)
		{
			ushort s = cur[k];
			Op op = PROG[s].op;
			if (op == MATCH)
			{
				return true;
			}
			else if (op == CHAR)
			{
				if (ch == PROG[s].c1) add_state(&nxt[0], &nxt_len, visited, gen, (ushort)(s + 1));
			}
			else if (op == RANGE)
			{
				if (ch >= PROG[s].c1 && ch <= PROG[s].c2) add_state(&nxt[0], &nxt_len, visited, gen, (ushort)(s + 1));
			}
			else if (op == ANY)
			{
				add_state(&nxt[0], &nxt_len, visited, gen, (ushort)(s + 1));
			}
		}
		cur_len = nxt_len;
		for (uint k = 0; k < cur_len; k++) cur[k] = nxt[k];
		if (cur_len == 0) return false;
	}

	for (uint k = 0; k < cur_len; k++)
	{
		if (PROG[cur[k]].op == MATCH) return true;
	}
	return false;
}

fn ulong splitmix64(ulong* st) @inline
{
	*st += 0x9E3779B97F4A7C15UL;
	ulong z = *st;
	z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL;
	z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL;
	return z ^ (z >> 31);
}

fn int main()
{
	char[LINE_LEN] line;
	uint[NUM_STATES] visited;
	uint gen = 0;
	ulong rng = 0xCAFEBABE12345678UL;
	ulong matches = 0;
	ulong checksum = 14695981039346656037UL;

	const char[16] HEX = "0123456789abcdef";

	for (uint idx = 0; idx < NUM_LINES; idx++)
	{
		ulong r0 = splitmix64(&rng);
		ulong r1 = splitmix64(&rng);
		for (uint i = 0; i < LINE_LEN; i++)
		{
			line[i] = (char)('a' + ((r0 + (ulong)(i * 7) + (ulong)idx) % 26));
		}

		uint pos = (uint)(r0 & 31);
		uint kind = (uint)((r0 >> 8) & 7);
		if (kind < 5)
		{
			if ((kind & 1) == 0)
			{
				line[pos++] = 'e';
				line[pos++] = 'r';
				line[pos++] = 'r';
			}
			else
			{
				line[pos++] = 'w';
				line[pos++] = 'a';
				line[pos++] = 'r';
				line[pos++] = 'n';
			}
			line[pos++] = (char)('0' + (r1 % 10));
			line[pos++] = (char)('0' + ((r1 >> 4) % 10));
			line[pos++] = (kind == 4) ? '_' : ':';
			line[pos++] = 's';
			line[pos++] = 'h';
			line[pos++] = 'd';
			if ((r1 & 3) == 0)
			{
				line[pos++] = 'd';
				line[pos++] = 'x';
			}
			else if ((r1 & 3) == 1)
			{
				line[pos++] = 'v';
				line[pos++] = 'k';
			}
			else
			{
				line[pos++] = 'g';
				line[pos++] = 'l';
			}
			line[pos++] = HEX[(r1 >> 8) & 15];
			line[pos++] = HEX[(r1 >> 12) & 15];
		}

		if (nfa_match(&line[0], LINE_LEN, &visited[0], &gen))
		{
			matches++;
			checksum = (checksum ^ (ulong)idx) * 1099511628211UL;
		}
	}

	io::printfn("RESULT=%d:%d", matches, checksum);
	return 0;
}
