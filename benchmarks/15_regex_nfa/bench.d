import core.stdc.stdio : printf;

enum ubyte OP_CHAR  = 0;
enum ubyte OP_RANGE = 1;
enum ubyte OP_ANY   = 2;
enum ubyte OP_SPLIT = 3;
enum ubyte OP_JMP   = 4;
enum ubyte OP_MATCH = 5;

struct Inst {
    ubyte op;
    ubyte c1;
    ubyte c2;
    ubyte pad;
    ushort x;
    ushort y;
}

immutable Inst[29] PROG = [
    Inst(OP_SPLIT, 0, 0, 0, 3, 1),
    Inst(OP_ANY,   0, 0, 0, 0, 0),
    Inst(OP_JMP,   0, 0, 0, 0, 0),
    Inst(OP_SPLIT, 0, 0, 0, 4, 8),
    Inst(OP_CHAR,  'e', 0, 0, 0, 0),
    Inst(OP_CHAR,  'r', 0, 0, 0, 0),
    Inst(OP_CHAR,  'r', 0, 0, 0, 0),
    Inst(OP_JMP,   0, 0, 0, 12, 0),
    Inst(OP_CHAR,  'w', 0, 0, 0, 0),
    Inst(OP_CHAR,  'a', 0, 0, 0, 0),
    Inst(OP_CHAR,  'r', 0, 0, 0, 0),
    Inst(OP_CHAR,  'n', 0, 0, 0, 0),
    Inst(OP_RANGE, '0', '9', 0, 0, 0),
    Inst(OP_SPLIT, 0, 0, 0, 12, 14),
    Inst(OP_CHAR,  ':', 0, 0, 0, 0),
    Inst(OP_RANGE, 'a', 'z', 0, 0, 0),
    Inst(OP_SPLIT, 0, 0, 0, 15, 17),
    Inst(OP_SPLIT, 0, 0, 0, 18, 21),
    Inst(OP_CHAR,  'd', 0, 0, 0, 0),
    Inst(OP_CHAR,  'x', 0, 0, 0, 0),
    Inst(OP_JMP,   0, 0, 0, 23, 0),
    Inst(OP_CHAR,  'v', 0, 0, 0, 0),
    Inst(OP_CHAR,  'k', 0, 0, 0, 0),
    Inst(OP_SPLIT, 0, 0, 0, 24, 26),
    Inst(OP_RANGE, '0', '9', 0, 0, 0),
    Inst(OP_JMP,   0, 0, 0, 27, 0),
    Inst(OP_RANGE, 'a', 'f', 0, 0, 0),
    Inst(OP_SPLIT, 0, 0, 0, 23, 28),
    Inst(OP_MATCH, 0, 0, 0, 0, 0),
];

enum uint NUM_STATES = 29;
enum uint NUM_LINES = 400_000;
enum uint LINE_LEN = 64;

void addState(ref ushort[NUM_STATES] list, ref uint len, ref uint[NUM_STATES] visited, uint gen, ushort pc) @nogc nothrow {
    ushort[64] stack = void;
    uint sp = 0;
    stack[sp++] = pc;
    while (sp > 0) {
        ushort s = stack[--sp];
        if (visited[s] == gen) continue;
        visited[s] = gen;
        ubyte op = PROG[s].op;
        if (op == OP_SPLIT) {
            stack[sp++] = PROG[s].y;
            stack[sp++] = PROG[s].x;
        } else if (op == OP_JMP) {
            stack[sp++] = PROG[s].x;
        } else {
            list[len++] = s;
        }
    }
}

bool nfaMatch(const(ubyte)* line, size_t len, ref uint[NUM_STATES] visited, ref uint gen_io) @nogc nothrow {
    ushort[NUM_STATES] cur = void;
    ushort[NUM_STATES] nxt = void;
    uint cur_len = 0;
    uint gen = ++gen_io;
    addState(cur, cur_len, visited, gen, 0);

    for (size_t i = 0; i < len; i++) {
        ubyte ch = line[i];
        uint nxt_len = 0;
        gen = ++gen_io;
        for (uint k = 0; k < cur_len; k++) {
            ushort s = cur[k];
            ubyte op = PROG[s].op;
            if (op == OP_MATCH) {
                return true;
            } else if (op == OP_CHAR) {
                if (ch == PROG[s].c1) addState(nxt, nxt_len, visited, gen, cast(ushort)(s + 1));
            } else if (op == OP_RANGE) {
                if (ch >= PROG[s].c1 && ch <= PROG[s].c2) addState(nxt, nxt_len, visited, gen, cast(ushort)(s + 1));
            } else if (op == OP_ANY) {
                addState(nxt, nxt_len, visited, gen, cast(ushort)(s + 1));
            }
        }
        cur_len = nxt_len;
        for (uint k = 0; k < cur_len; k++) cur[k] = nxt[k];
        if (cur_len == 0) return false;
    }

    for (uint k = 0; k < cur_len; k++) {
        if (PROG[cur[k]].op == OP_MATCH) return true;
    }
    return false;
}

ulong splitmix64(ref ulong st) @nogc nothrow {
    st += 0x9E3779B97F4A7C15UL;
    ulong z = st;
    z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL;
    z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL;
    return z ^ (z >> 31);
}

void main() {
    ubyte[LINE_LEN] line = void;
    uint[NUM_STATES] visited = 0;
    uint gen = 0;
    ulong rng = 0xCAFEBABE12345678UL;
    ulong matches = 0;
    ulong checksum = 14695981039346656037UL;
    immutable string hex = "0123456789abcdef";

    for (uint idx = 0; idx < NUM_LINES; idx++) {
        ulong r0 = splitmix64(rng);
        ulong r1 = splitmix64(rng);
        for (uint i = 0; i < LINE_LEN; i++) {
            line[i] = cast(ubyte)('a' + ((r0 + i * 7 + idx) % 26));
        }

        uint pos = cast(uint)(r0 & 31);
        uint kind = cast(uint)((r0 >> 8) & 7);
        if (kind < 5) {
            if ((kind & 1) == 0) {
                line[pos++] = 'e'; line[pos++] = 'r'; line[pos++] = 'r';
            } else {
                line[pos++] = 'w'; line[pos++] = 'a'; line[pos++] = 'r'; line[pos++] = 'n';
            }
            line[pos++] = cast(ubyte)('0' + (r1 % 10));
            line[pos++] = cast(ubyte)('0' + ((r1 >> 4) % 10));
            line[pos++] = (kind == 4) ? '_' : ':';
            line[pos++] = 's'; line[pos++] = 'h'; line[pos++] = 'd';
            if ((r1 & 3) == 0) {
                line[pos++] = 'd'; line[pos++] = 'x';
            } else if ((r1 & 3) == 1) {
                line[pos++] = 'v'; line[pos++] = 'k';
            } else {
                line[pos++] = 'g'; line[pos++] = 'l';
            }
            line[pos++] = cast(ubyte)hex[cast(size_t)((r1 >> 8) & 15)];
            line[pos++] = cast(ubyte)hex[cast(size_t)((r1 >> 12) & 15)];
        }

        if (nfaMatch(line.ptr, LINE_LEN, visited, gen)) {
            matches++;
            checksum = (checksum ^ cast(ulong)idx) * 1099511628211UL;
        }
    }

    printf("RESULT=%llu:%llu\n", matches, checksum);
}
