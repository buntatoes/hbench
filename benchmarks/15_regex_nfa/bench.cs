using System;
using System.Globalization;
using System.Runtime.CompilerServices;

class Program
{
    const byte OP_CHAR  = 0;
    const byte OP_RANGE = 1;
    const byte OP_ANY   = 2;
    const byte OP_SPLIT = 3;
    const byte OP_JMP   = 4;
    const byte OP_MATCH = 5;

    readonly struct Inst
    {
        public readonly byte Op;
        public readonly byte C1;
        public readonly byte C2;
        public readonly ushort X;
        public readonly ushort Y;

        public Inst(byte op, byte c1, byte c2, ushort x, ushort y)
        {
            Op = op;
            C1 = c1;
            C2 = c2;
            X = x;
            Y = y;
        }
    }

    // Pattern: .*(err|warn)[0-9]+:[a-z]+(dx|vk)[0-9a-f]+
    static readonly Inst[] PROG =
    {
        // 0..2: .*
        new Inst(OP_SPLIT, 0, 0, 3, 1),
        new Inst(OP_ANY,   0, 0, 0, 0),
        new Inst(OP_JMP,   0, 0, 0, 0),
        // 3..12: (err|warn)
        new Inst(OP_SPLIT, 0, 0, 4, 8),
        new Inst(OP_CHAR,  (byte)'e', 0, 0, 0),
        new Inst(OP_CHAR,  (byte)'r', 0, 0, 0),
        new Inst(OP_CHAR,  (byte)'r', 0, 0, 0),
        new Inst(OP_JMP,   0, 0, 12, 0),
        new Inst(OP_CHAR,  (byte)'w', 0, 0, 0),
        new Inst(OP_CHAR,  (byte)'a', 0, 0, 0),
        new Inst(OP_CHAR,  (byte)'r', 0, 0, 0),
        new Inst(OP_CHAR,  (byte)'n', 0, 0, 0),
        // 12..13: [0-9]+
        new Inst(OP_RANGE, (byte)'0', (byte)'9', 0, 0),
        new Inst(OP_SPLIT, 0, 0, 12, 14),
        // 14: ':'
        new Inst(OP_CHAR,  (byte)':', 0, 0, 0),
        // 15..16: [a-z]+
        new Inst(OP_RANGE, (byte)'a', (byte)'z', 0, 0),
        new Inst(OP_SPLIT, 0, 0, 15, 17),
        // 17..22: (dx|vk)
        new Inst(OP_SPLIT, 0, 0, 18, 21),
        new Inst(OP_CHAR,  (byte)'d', 0, 0, 0),
        new Inst(OP_CHAR,  (byte)'x', 0, 0, 0),
        new Inst(OP_JMP,   0, 0, 23, 0),
        new Inst(OP_CHAR,  (byte)'v', 0, 0, 0),
        new Inst(OP_CHAR,  (byte)'k', 0, 0, 0),
        // 23..26: ([0-9]|[a-f])+
        new Inst(OP_SPLIT, 0, 0, 24, 26),
        new Inst(OP_RANGE, (byte)'0', (byte)'9', 0, 0),
        new Inst(OP_JMP,   0, 0, 27, 0),
        new Inst(OP_RANGE, (byte)'a', (byte)'f', 0, 0),
        new Inst(OP_SPLIT, 0, 0, 23, 28),
        // 28: MATCH
        new Inst(OP_MATCH, 0, 0, 0, 0)
    };

    const int NUM_STATES = 29;
    const uint NUM_LINES = 400000;
    const int LINE_LEN = 64;

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    static void AddState(Span<ushort> list, ref int len, Span<uint> visited, uint gen, ushort pc)
    {
        Span<ushort> stack = stackalloc ushort[64];
        int sp = 0;
        stack[sp++] = pc;
        Inst[] prog = PROG;
        while (sp > 0)
        {
            ushort s = stack[--sp];
            if (visited[s] == gen) continue;
            visited[s] = gen;
            byte op = prog[s].Op;
            if (op == OP_SPLIT)
            {
                stack[sp++] = prog[s].Y;
                stack[sp++] = prog[s].X;
            }
            else if (op == OP_JMP)
            {
                stack[sp++] = prog[s].X;
            }
            else
            {
                list[len++] = s;
            }
        }
    }

    static bool NfaMatch(ReadOnlySpan<byte> line, Span<uint> visited, ref uint genIo)
    {
        Span<ushort> cur = stackalloc ushort[NUM_STATES];
        Span<ushort> nxt = stackalloc ushort[NUM_STATES];
        int curLen = 0;
        uint gen = unchecked(++genIo);
        AddState(cur, ref curLen, visited, gen, 0);

        Inst[] prog = PROG;
        for (int i = 0; i < line.Length; i++)
        {
            byte ch = line[i];
            int nxtLen = 0;
            gen = unchecked(++genIo);
            for (int k = 0; k < curLen; k++)
            {
                ushort s = cur[k];
                byte op = prog[s].Op;
                if (op == OP_MATCH)
                {
                    return true;
                }
                else if (op == OP_CHAR)
                {
                    if (ch == prog[s].C1) AddState(nxt, ref nxtLen, visited, gen, (ushort)(s + 1));
                }
                else if (op == OP_RANGE)
                {
                    if (ch >= prog[s].C1 && ch <= prog[s].C2) AddState(nxt, ref nxtLen, visited, gen, (ushort)(s + 1));
                }
                else if (op == OP_ANY)
                {
                    AddState(nxt, ref nxtLen, visited, gen, (ushort)(s + 1));
                }
            }
            curLen = nxtLen;
            for (int k = 0; k < curLen; k++) cur[k] = nxt[k];
            if (curLen == 0) return false;
        }

        for (int k = 0; k < curLen; k++)
        {
            if (prog[cur[k]].Op == OP_MATCH) return true;
        }
        return false;
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    static ulong SplitMix64(ref ulong st)
    {
        unchecked
        {
            ulong s = (st += 0x9E3779B97F4A7C15UL);
            ulong z = s;
            z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL;
            z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL;
            return z ^ (z >> 31);
        }
    }

    static void Main()
    {
        Span<byte> line = stackalloc byte[LINE_LEN];
        Span<uint> visited = stackalloc uint[NUM_STATES];
        uint gen = 0;
        ulong rng = 0xCAFEBABE12345678UL;
        ulong matches = 0;
        ulong checksum = 14695981039346656037UL;

        ReadOnlySpan<byte> hex = "0123456789abcdef"u8;

        unchecked
        {
            for (uint idx = 0; idx < NUM_LINES; idx++)
            {
                ulong r0 = SplitMix64(ref rng);
                ulong r1 = SplitMix64(ref rng);
                for (int i = 0; i < LINE_LEN; i++)
                {
                    line[i] = (byte)('a' + ((r0 + (ulong)(i * 7) + (ulong)idx) % 26UL));
                }

                int pos = (int)(r0 & 31UL);
                uint kind = (uint)((r0 >> 8) & 7UL);
                if (kind < 5u)
                {
                    if ((kind & 1u) == 0)
                    {
                        line[pos++] = (byte)'e'; line[pos++] = (byte)'r'; line[pos++] = (byte)'r';
                    }
                    else
                    {
                        line[pos++] = (byte)'w'; line[pos++] = (byte)'a'; line[pos++] = (byte)'r'; line[pos++] = (byte)'n';
                    }
                    line[pos++] = (byte)('0' + (r1 % 10UL));
                    line[pos++] = (byte)('0' + ((r1 >> 4) % 10UL));
                    line[pos++] = (kind == 4u) ? (byte)'_' : (byte)':';
                    line[pos++] = (byte)'s'; line[pos++] = (byte)'h'; line[pos++] = (byte)'d';
                    if ((r1 & 3UL) == 0)
                    {
                        line[pos++] = (byte)'d'; line[pos++] = (byte)'x';
                    }
                    else if ((r1 & 3UL) == 1)
                    {
                        line[pos++] = (byte)'v'; line[pos++] = (byte)'k';
                    }
                    else
                    {
                        line[pos++] = (byte)'g'; line[pos++] = (byte)'l';
                    }
                    line[pos++] = hex[(int)((r1 >> 8) & 15UL)];
                    line[pos++] = hex[(int)((r1 >> 12) & 15UL)];
                }

                if (NfaMatch(line, visited, ref gen))
                {
                    matches++;
                    checksum = (checksum ^ (ulong)idx) * 1099511628211UL;
                }
            }
        }

        Console.WriteLine(string.Create(CultureInfo.InvariantCulture, $"RESULT={matches}:{checksum}"));
    }
}
