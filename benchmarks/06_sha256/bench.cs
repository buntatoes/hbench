using System;
using System.Numerics;
using System.Runtime.CompilerServices;
using System.Text;

class Program
{
    static readonly uint[] K =
    {
        0x428a2f98u, 0x71374491u, 0xb5c0fbcfu, 0xe9b5dba5u, 0x3956c25bu, 0x59f111f1u, 0x923f82a4u, 0xab1c5ed5u,
        0xd807aa98u, 0x12835b01u, 0x243185beu, 0x550c7dc3u, 0x72be5d74u, 0x80deb1feu, 0x9bdc06a7u, 0xc19bf174u,
        0xe49b69c1u, 0xefbe4786u, 0x0fc19dc6u, 0x240ca1ccu, 0x2de92c6fu, 0x4a7484aau, 0x5cb0a9dcu, 0x76f988dau,
        0x983e5152u, 0xa831c66du, 0xb00327c8u, 0xbf597fc7u, 0xc6e00bf3u, 0xd5a79147u, 0x06ca6351u, 0x14292967u,
        0x27b70a85u, 0x2e1b2138u, 0x4d2c6dfcu, 0x53380d13u, 0x650a7354u, 0x766a0abbu, 0x81c2c92eu, 0x92722c85u,
        0xa2bfe8a1u, 0xa81a664bu, 0xc24b8b70u, 0xc76c51a3u, 0xd192e819u, 0xd6990624u, 0xf40e3585u, 0x106aa070u,
        0x19a4c116u, 0x1e376c08u, 0x2748774cu, 0x34b0bcb5u, 0x391c0cb3u, 0x4ed8aa4au, 0x5b9cca4fu, 0x682e6ff3u,
        0x748f82eeu, 0x78a5636fu, 0x84c87814u, 0x8cc70208u, 0x90befffau, 0xa4506cebu, 0xbef9a3f7u, 0xc67178f2u
    };

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    static uint Rotr32(uint x, int n) => BitOperations.RotateRight(x, n);

    sealed class Sha256
    {
        public readonly uint[] H = new uint[8];
        public readonly byte[] Buf = new byte[64];
        public int BufLen;
        public ulong TotalLen;

        public void Init()
        {
            H[0] = 0x6a09e667u; H[1] = 0xbb67ae85u; H[2] = 0x3c6ef372u; H[3] = 0xa54ff53au;
            H[4] = 0x510e527fu; H[5] = 0x9b05688cu; H[6] = 0x1f83d9abu; H[7] = 0x5be0cd19u;
            BufLen = 0;
            TotalLen = 0;
        }

        void Compress(ReadOnlySpan<byte> blk)
        {
            unchecked
            {
                Span<uint> w = stackalloc uint[64];
                for (int i = 0; i < 16; i++)
                {
                    int o = i * 4;
                    w[i] = ((uint)blk[o] << 24) | ((uint)blk[o + 1] << 16) |
                           ((uint)blk[o + 2] << 8) | (uint)blk[o + 3];
                }
                for (int i = 16; i < 64; i++)
                {
                    uint s0 = Rotr32(w[i - 15], 7) ^ Rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
                    uint s1 = Rotr32(w[i - 2], 17) ^ Rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
                    w[i] = w[i - 16] + s0 + w[i - 7] + s1;
                }

                uint a = H[0], b = H[1], c = H[2], d = H[3];
                uint e = H[4], f = H[5], g = H[6], h = H[7];
                uint[] k = K;

                for (int i = 0; i < 64; i++)
                {
                    uint s1 = Rotr32(e, 6) ^ Rotr32(e, 11) ^ Rotr32(e, 25);
                    uint ch = (e & f) ^ ((~e) & g);
                    uint t1 = h + s1 + ch + k[i] + w[i];
                    uint s0 = Rotr32(a, 2) ^ Rotr32(a, 13) ^ Rotr32(a, 22);
                    uint maj = (a & b) ^ (a & c) ^ (b & c);
                    uint t2 = s0 + maj;
                    h = g; g = f; f = e; e = d + t1;
                    d = c; c = b; b = a; a = t1 + t2;
                }

                H[0] += a; H[1] += b; H[2] += c; H[3] += d;
                H[4] += e; H[5] += f; H[6] += g; H[7] += h;
            }
        }

        public void Update(ReadOnlySpan<byte> data)
        {
            int len = data.Length;
            TotalLen += (ulong)len;
            int off = 0;
            if (BufLen > 0)
            {
                int need = 64 - BufLen;
                int take = len < need ? len : need;
                data.Slice(0, take).CopyTo(Buf.AsSpan(BufLen));
                BufLen += take;
                off += take;
                if (BufLen == 64)
                {
                    Compress(Buf);
                    BufLen = 0;
                }
            }
            while (off + 64 <= len)
            {
                Compress(data.Slice(off, 64));
                off += 64;
            }
            if (off < len)
            {
                int rem = len - off;
                data.Slice(off, rem).CopyTo(Buf.AsSpan(BufLen));
                BufLen += rem;
            }
        }

        public void Finish(Span<byte> digest)
        {
            ulong bits = TotalLen * 8UL;
            Buf[BufLen++] = 0x80;
            if (BufLen > 56)
            {
                while (BufLen < 64) Buf[BufLen++] = 0;
                Compress(Buf);
                BufLen = 0;
            }
            while (BufLen < 56) Buf[BufLen++] = 0;
            for (int i = 0; i < 8; i++)
            {
                Buf[56 + i] = (byte)((bits >> (56 - i * 8)) & 0xFFUL);
            }
            Compress(Buf);
            for (int i = 0; i < 8; i++)
            {
                uint v = H[i];
                digest[i * 4]     = (byte)(v >> 24);
                digest[i * 4 + 1] = (byte)(v >> 16);
                digest[i * 4 + 2] = (byte)(v >> 8);
                digest[i * 4 + 3] = (byte)v;
            }
        }
    }

    static void Main()
    {
        const int chunkLen = 1048576;
        byte[] chunk = new byte[chunkLen];
        unchecked
        {
            for (int i = 0; i < chunkLen; i++)
            {
                chunk[i] = (byte)(((i * 31 + 17) ^ (i >> 7)) & 0xFF);
            }
        }

        var st = new Sha256();
        st.Init();
        for (int r = 0; r < 128; r++)
        {
            st.Update(chunk);
        }
        Span<byte> digest = stackalloc byte[32];
        st.Finish(digest);

        var sb = new StringBuilder(7 + 64);
        sb.Append("RESULT=");
        for (int i = 0; i < 32; i++)
        {
            sb.Append(digest[i].ToString("x2"));
        }
        Console.WriteLine(sb.ToString());
    }
}
