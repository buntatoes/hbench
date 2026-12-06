import core.stdc.stdio : printf;
import core.stdc.stdlib : malloc, realloc, free;

enum uint NUM_NODES = 200_000;
enum size_t DEG = 6;
enum size_t NUM_EDGES = NUM_NODES * DEG;
enum ulong INF_DIST = 0x3fff_ffff_ffff_ffffUL;

ulong splitmix64(ref ulong state) @nogc nothrow {
    state += 0x9e3779b97f4a7c15UL;
    ulong z = state;
    z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9UL;
    z = (z ^ (z >> 27)) * 0x94d049bb133111ebUL;
    return z ^ (z >> 31);
}

struct HeapItem {
    ulong dist;
    uint node;
}

void heapPush(ref HeapItem* buf, ref size_t len, ref size_t cap, ulong dist, uint node) @nogc nothrow {
    if (len == cap) {
        size_t ncap = (cap == 0) ? 1024 : (cap * 2);
        buf = cast(HeapItem*)realloc(buf, ncap * HeapItem.sizeof);
        cap = ncap;
    }
    size_t i = len;
    len++;
    HeapItem* h = buf;
    while (i > 0) {
        size_t p = (i - 1) >> 1;
        if (h[p].dist <= dist) break;
        h[i] = h[p];
        i = p;
    }
    h[i].dist = dist;
    h[i].node = node;
}

HeapItem heapPop(HeapItem* h, ref size_t len) @nogc nothrow {
    HeapItem top = h[0];
    len--;
    size_t n = len;
    if (n > 0) {
        HeapItem last = h[n];
        size_t i = 0;
        for (;;) {
            size_t l = (i << 1) + 1;
            if (l >= n) break;
            size_t r = l + 1;
            size_t c = (r < n && h[r].dist < h[l].dist) ? r : l;
            if (last.dist <= h[c].dist) break;
            h[i] = h[c];
            i = c;
        }
        h[i] = last;
    }
    return top;
}

int main() @nogc nothrow {
    uint* to = cast(uint*)malloc(NUM_EDGES * uint.sizeof);
    uint* wt = cast(uint*)malloc(NUM_EDGES * uint.sizeof);
    ulong* dist = cast(ulong*)malloc(NUM_NODES * ulong.sizeof);
    if (to is null || wt is null || dist is null) return 1;

    ulong rng = 0x123456789abcdef0UL;
    for (uint u = 0; u < NUM_NODES; u++) {
        size_t base = cast(size_t)u * DEG;
        to[base] = (u + 1 < NUM_NODES) ? (u + 1) : 0;
        wt[base] = cast(uint)((splitmix64(rng) % 997UL) + 1UL);
        for (size_t k = 1; k < DEG; k++) {
            ulong r1 = splitmix64(rng);
            ulong r2 = splitmix64(rng);
            to[base + k] = cast(uint)(r1 % NUM_NODES);
            wt[base + k] = cast(uint)((r2 % 997UL) + 1UL);
        }
    }

    HeapItem* heap = null;
    size_t hcap = 0;
    ulong checksum = 0;
    ulong maxDist = 0;

    for (uint src = 0; src < 3; src++) {
        for (uint i = 0; i < NUM_NODES; i++) dist[i] = INF_DIST;
        size_t hlen = 0;
        dist[src] = 0;
        heapPush(heap, hlen, hcap, 0, src);

        while (hlen > 0) {
            HeapItem cur = heapPop(heap, hlen);
            if (cur.dist > dist[cur.node]) continue;
            size_t base = cast(size_t)cur.node * DEG;
            for (size_t k = 0; k < DEG; k++) {
                uint v = to[base + k];
                ulong nd = cur.dist + cast(ulong)wt[base + k];
                if (nd < dist[v]) {
                    dist[v] = nd;
                    heapPush(heap, hlen, hcap, nd, v);
                }
            }
        }

        for (uint i = 0; i < NUM_NODES; i++) {
            checksum += dist[i];
            if (dist[i] > maxDist) maxDist = dist[i];
        }
    }

    printf("RESULT=%llu %llu\n", checksum, maxDist);
    free(heap);
    free(dist);
    free(wt);
    free(to);
    return 0;
}
