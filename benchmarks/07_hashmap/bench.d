import core.stdc.stdio : printf;
import core.stdc.stdlib : malloc, calloc, free, abort;

pragma(inline, true)
ulong mix64(ulong x) @nogc nothrow {
    x += 0x9E3779B97F4A7C15UL;
    x = (x ^ (x >> 30)) * 0xBF58476D1CE4E5B9UL;
    x = (x ^ (x >> 27)) * 0x94D049BB133111EBUL;
    return x ^ (x >> 31);
}

struct HashMap {
    ulong* keys;
    ulong* vals;
    ubyte* states;
    size_t cap;
    size_t count;
    size_t used;

    void allocTable(size_t newCap) @nogc nothrow {
        keys = cast(ulong*)malloc(newCap * ulong.sizeof);
        vals = cast(ulong*)malloc(newCap * ulong.sizeof);
        states = cast(ubyte*)calloc(newCap, 1);
        if (keys is null || vals is null || states is null) abort();
        cap = newCap;
        count = 0;
        used = 0;
    }

    void rehash(size_t newCap) @nogc nothrow {
        ulong* ok = keys;
        ulong* ov = vals;
        ubyte* os = states;
        size_t ocap = cap;
        allocTable(newCap);
        for (size_t i = 0; i < ocap; i++) {
            if (os[i] == 1) {
                put(ok[i], ov[i]);
            }
        }
        free(ok);
        free(ov);
        free(os);
    }

    void put(ulong key, ulong val) @nogc nothrow {
        if ((used + 1) * 10 >= cap * 7) {
            size_t nextCap = (count * 2 < cap) ? cap : (cap * 2);
            rehash(nextCap);
        }
        size_t mask = cap - 1;
        size_t idx = cast(size_t)(mix64(key) & mask);
        size_t firstTomb = size_t.max;
        for (;;) {
            ubyte st = states[idx];
            if (st == 0) {
                size_t target = (firstTomb != size_t.max) ? firstTomb : idx;
                if (firstTomb == size_t.max) used++;
                keys[target] = key;
                vals[target] = val;
                states[target] = 1;
                count++;
                return;
            }
            if (st == 1 && keys[idx] == key) {
                vals[idx] = val;
                return;
            }
            if (st == 2 && firstTomb == size_t.max) {
                firstTomb = idx;
            }
            idx = (idx + 1) & mask;
        }
    }

    bool get(ulong key, out ulong outVal) const @nogc nothrow {
        size_t mask = cap - 1;
        size_t idx = cast(size_t)(mix64(key) & mask);
        for (;;) {
            ubyte st = states[idx];
            if (st == 0) return false;
            if (st == 1 && keys[idx] == key) {
                outVal = vals[idx];
                return true;
            }
            idx = (idx + 1) & mask;
        }
    }

    bool del(ulong key) @nogc nothrow {
        size_t mask = cap - 1;
        size_t idx = cast(size_t)(mix64(key) & mask);
        for (;;) {
            ubyte st = states[idx];
            if (st == 0) return false;
            if (st == 1 && keys[idx] == key) {
                states[idx] = 2;
                count--;
                return true;
            }
            idx = (idx + 1) & mask;
        }
    }
}

int main() {
    HashMap m;
    m.allocTable(16);

    for (ulong i = 0; i < 1_500_000UL; i++) {
        m.put(mix64(i + 1UL), i * 3UL + 7UL);
    }
    for (ulong i = 0; i < 500_000UL; i++) {
        m.del(mix64(i + 1UL));
    }
    for (ulong i = 1_500_000UL; i < 2_000_000UL; i++) {
        m.put(mix64(i + 1UL), i * 3UL + 7UL);
    }

    ulong found = 0;
    ulong vsum = 0;
    for (ulong i = 0; i < 2_000_000UL; i++) {
        ulong v = 0;
        if (m.get(mix64(i + 1UL), v)) {
            found++;
            vsum += v;
        }
    }

    printf("RESULT=%llu:%llu:%llu\n", cast(ulong)m.count, found, vsum);
    free(m.keys);
    free(m.vals);
    free(m.states);
    return 0;
}
