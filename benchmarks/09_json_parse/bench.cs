using System;
using System.Globalization;
using System.Runtime.CompilerServices;

class Program
{
    struct Parser
    {
        public byte[] Buf;
        public int Len;
        public int Pos;
        public long ObjCount;
        public long StrBytes;
        public long IntSum;
        public long DecSum;
        public long TrueCount;

        [MethodImpl(MethodImplOptions.AggressiveInlining)]
        public void SkipWs()
        {
            while (Pos < Len)
            {
                byte c = Buf[Pos];
                if (c == (byte)' ' || c == (byte)'\n' || c == (byte)'\r' || c == (byte)'\t')
                {
                    Pos++;
                }
                else
                {
                    break;
                }
            }
        }

        public void ParseString()
        {
            Pos++; // opening '"'
            while (Pos < Len)
            {
                byte c = Buf[Pos++];
                if (c == (byte)'"') return;
                if (c == (byte)'\\' && Pos < Len)
                {
                    Pos++;
                    StrBytes++;
                }
                else
                {
                    StrBytes++;
                }
            }
        }

        public void ParseObject()
        {
            ObjCount++;
            Pos++; // '{'
            SkipWs();
            if (Pos < Len && Buf[Pos] == (byte)'}')
            {
                Pos++;
                return;
            }
            while (Pos < Len)
            {
                SkipWs();
                ParseString();
                SkipWs();
                if (Pos < Len && Buf[Pos] == (byte)':') Pos++;
                ParseValue();
                SkipWs();
                if (Pos < Len && Buf[Pos] == (byte)',')
                {
                    Pos++;
                }
                else if (Pos < Len && Buf[Pos] == (byte)'}')
                {
                    Pos++;
                    return;
                }
                else
                {
                    return;
                }
            }
        }

        public void ParseArray()
        {
            Pos++; // '['
            SkipWs();
            if (Pos < Len && Buf[Pos] == (byte)']')
            {
                Pos++;
                return;
            }
            while (Pos < Len)
            {
                ParseValue();
                SkipWs();
                if (Pos < Len && Buf[Pos] == (byte)',')
                {
                    Pos++;
                }
                else if (Pos < Len && Buf[Pos] == (byte)']')
                {
                    Pos++;
                    return;
                }
                else
                {
                    return;
                }
            }
        }

        public void ParseNumber()
        {
            long sign = 1;
            if (Pos < Len && Buf[Pos] == (byte)'-')
            {
                sign = -1;
                Pos++;
            }
            long iv = 0;
            while (Pos < Len)
            {
                byte c = Buf[Pos];
                if (c >= (byte)'0' && c <= (byte)'9')
                {
                    iv = iv * 10 + (long)(c - (byte)'0');
                    Pos++;
                }
                else
                {
                    break;
                }
            }
            if (Pos < Len && Buf[Pos] == (byte)'.')
            {
                Pos++;
                long frac = 0;
                int digits = 0;
                while (Pos < Len)
                {
                    byte c = Buf[Pos];
                    if (c >= (byte)'0' && c <= (byte)'9')
                    {
                        if (digits < 2)
                        {
                            frac = frac * 10 + (long)(c - (byte)'0');
                            digits++;
                        }
                        Pos++;
                    }
                    else
                    {
                        break;
                    }
                }
                while (digits < 2)
                {
                    frac *= 10;
                    digits++;
                }
                DecSum += sign * (iv * 100 + frac);
            }
            else
            {
                IntSum += sign * iv;
            }
        }

        public void ParseValue()
        {
            SkipWs();
            if (Pos >= Len) return;
            byte c = Buf[Pos];
            if (c == (byte)'{')
            {
                ParseObject();
            }
            else if (c == (byte)'[')
            {
                ParseArray();
            }
            else if (c == (byte)'"')
            {
                ParseString();
            }
            else if (c == (byte)'t')
            {
                TrueCount++;
                Pos += 4;
            }
            else if (c == (byte)'f')
            {
                Pos += 5;
            }
            else if (c == (byte)'n')
            {
                Pos += 4;
            }
            else
            {
                ParseNumber();
            }
        }
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    static int AppendStr(byte[] dst, int pos, ReadOnlySpan<byte> s)
    {
        s.CopyTo(dst.AsSpan(pos));
        return pos + s.Length;
    }

    static int AppendI64(byte[] dst, int pos, long v)
    {
        if (v < 0)
        {
            dst[pos++] = (byte)'-';
            v = -v;
        }
        Span<byte> tmp = stackalloc byte[32];
        int n = 0;
        if (v == 0)
        {
            tmp[n++] = (byte)'0';
        }
        else
        {
            while (v > 0)
            {
                tmp[n++] = (byte)('0' + (v % 10));
                v /= 10;
            }
        }
        while (n > 0) dst[pos++] = tmp[--n];
        return pos;
    }

    static void Main()
    {
        const long count = 100000;
        int cap = (int)count * 128 + 64;
        byte[] buf = new byte[cap];

        int pos = 0;
        buf[pos++] = (byte)'[';
        for (long i = 0; i < count; i++)
        {
            if (i > 0) buf[pos++] = (byte)',';
            pos = AppendStr(buf, pos, "{\"id\":"u8);
            pos = AppendI64(buf, pos, i);
            pos = AppendStr(buf, pos, (i % 3 != 0) ? ",\"active\":true,\"score\":"u8 : ",\"active\":false,\"score\":"u8);
            pos = AppendI64(buf, pos, (i * 17) % 1000);
            buf[pos++] = (byte)'.';
            long frac = (i * 31) % 100;
            if (frac < 10) buf[pos++] = (byte)'0';
            pos = AppendI64(buf, pos, frac);
            pos = AppendStr(buf, pos, ((i & 1) == 0) ? ",\"tags\":[\"alpha\","u8 : ",\"tags\":[\"gamma\","u8);
            pos = AppendStr(buf, pos, ((i & 2) == 0) ? "\"beta\"],\"meta\":{\"x\":"u8 : "\"delta\"],\"meta\":{\"x\":"u8);
            pos = AppendI64(buf, pos, (i * 13) % 500);
            pos = AppendStr(buf, pos, ",\"y\":"u8);
            pos = AppendI64(buf, pos, -((i * 7) % 500));
            pos = AppendStr(buf, pos, "}}"u8);
        }
        buf[pos++] = (byte)']';

        var p = new Parser
        {
            Buf = buf,
            Len = pos,
            Pos = 0,
            ObjCount = 0,
            StrBytes = 0,
            IntSum = 0,
            DecSum = 0,
            TrueCount = 0
        };
        p.ParseValue();

        Console.WriteLine(string.Create(
            CultureInfo.InvariantCulture,
            $"RESULT={p.ObjCount}:{p.StrBytes}:{p.IntSum}:{p.DecSum}:{p.TrueCount}"));
    }
}
