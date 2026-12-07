using System;
using System.Globalization;
using System.Runtime.CompilerServices;

class Program
{
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    static ulong Mix64(ulong x)
    {
        unchecked
        {
            x += 0x9E3779B97F4A7C15UL;
            x = (x ^ (x >> 30)) * 0xBF58476D1CE4E5B9UL;
            x = (x ^ (x >> 27)) * 0x94D049BB133111EBUL;
            return x ^ (x >> 31);
        }
    }

    sealed class HashMap
    {
        ulong[] _keys;
        ulong[] _vals;
        byte[] _states;
        int _cap;
        public int Count;
        int _used;

        public HashMap(int cap)
        {
            Alloc(cap);
        }

        void Alloc(int cap)
        {
            _keys = new ulong[cap];
            _vals = new ulong[cap];
            _states = new byte[cap];
            _cap = cap;
            Count = 0;
            _used = 0;
        }

        void Rehash(int newCap)
        {
            ulong[] ok = _keys;
            ulong[] ov = _vals;
            byte[] os = _states;
            int ocap = _cap;
            Alloc(newCap);
            for (int i = 0; i < ocap; i++)
            {
                if (os[i] == 1)
                {
                    Put(ok[i], ov[i]);
                }
            }
        }

        public void Put(ulong key, ulong val)
        {
            if ((long)(_used + 1) * 10 >= (long)_cap * 7)
            {
                int nextCap = (Count * 2 < _cap) ? _cap : (_cap * 2);
                Rehash(nextCap);
            }
            int mask = _cap - 1;
            int idx = (int)(Mix64(key) & (ulong)mask);
            int firstTomb = -1;
            for (; ; )
            {
                byte st = _states[idx];
                if (st == 0)
                {
                    int target = (firstTomb != -1) ? firstTomb : idx;
                    if (firstTomb == -1) _used++;
                    _keys[target] = key;
                    _vals[target] = val;
                    _states[target] = 1;
                    Count++;
                    return;
                }
                if (st == 1 && _keys[idx] == key)
                {
                    _vals[idx] = val;
                    return;
                }
                if (st == 2 && firstTomb == -1)
                {
                    firstTomb = idx;
                }
                idx = (idx + 1) & mask;
            }
        }

        public bool Get(ulong key, out ulong val)
        {
            int mask = _cap - 1;
            int idx = (int)(Mix64(key) & (ulong)mask);
            for (; ; )
            {
                byte st = _states[idx];
                if (st == 0)
                {
                    val = 0;
                    return false;
                }
                if (st == 1 && _keys[idx] == key)
                {
                    val = _vals[idx];
                    return true;
                }
                idx = (idx + 1) & mask;
            }
        }

        public bool Del(ulong key)
        {
            int mask = _cap - 1;
            int idx = (int)(Mix64(key) & (ulong)mask);
            for (; ; )
            {
                byte st = _states[idx];
                if (st == 0) return false;
                if (st == 1 && _keys[idx] == key)
                {
                    _states[idx] = 2;
                    Count--;
                    return true;
                }
                idx = (idx + 1) & mask;
            }
        }
    }

    static void Main()
    {
        var m = new HashMap(16);

        unchecked
        {
            for (ulong i = 0; i < 1500000UL; i++)
            {
                m.Put(Mix64(i + 1UL), i * 3UL + 7UL);
            }
            for (ulong i = 0; i < 500000UL; i++)
            {
                m.Del(Mix64(i + 1UL));
            }
            for (ulong i = 1500000UL; i < 2000000UL; i++)
            {
                m.Put(Mix64(i + 1UL), i * 3UL + 7UL);
            }

            ulong found = 0;
            ulong vsum = 0;
            for (ulong i = 0; i < 2000000UL; i++)
            {
                if (m.Get(Mix64(i + 1UL), out ulong v))
                {
                    found++;
                    vsum += v;
                }
            }

            Console.WriteLine(string.Create(
                CultureInfo.InvariantCulture,
                $"RESULT={(ulong)m.Count}:{found}:{vsum}"));
        }
    }
}
