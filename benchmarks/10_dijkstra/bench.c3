module bench;

import std::io;

const uint NUM_NODES = 200_000;
const usz DEG = 6;
const usz NUM_EDGES = (usz)NUM_NODES * DEG;
const ulong INF_DIST = 0x3fffffffffffffffUL;

fn ulong splitmix64(ulong* state) @inline
{
	*state += 0x9e3779b97f4a7c15UL;
	ulong z = *state;
	z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9UL;
	z = (z ^ (z >> 27)) * 0x94d049bb133111ebUL;
	return z ^ (z >> 31);
}

struct HeapItem
{
	ulong dist;
	uint node;
}

fn void heap_push(HeapItem** buf, usz* len, usz* cap, ulong dist, uint node)
{
	if (*len == *cap)
	{
		usz ncap = (*cap == 0) ? 1024 : (*cap * 2);
		*buf = (HeapItem*)realloc(*buf, (sz)(ncap * HeapItem::size));
		*cap = ncap;
	}
	usz i = (*len)++;
	HeapItem* h = *buf;
	while (i > 0)
	{
		usz p = (i - 1) >> 1;
		if (h[p].dist <= dist) break;
		h[i] = h[p];
		i = p;
	}
	h[i].dist = dist;
	h[i].node = node;
}

fn HeapItem heap_pop(HeapItem* h, usz* len)
{
	HeapItem top = h[0];
	usz n = --(*len);
	if (n > 0)
	{
		HeapItem last = h[n];
		usz i = 0;
		while (true)
		{
			usz l = (i << 1) + 1;
			if (l >= n) break;
			usz r = l + 1;
			usz c = (r < n && h[r].dist < h[l].dist) ? r : l;
			if (last.dist <= h[c].dist) break;
			h[i] = h[c];
			i = c;
		}
		h[i] = last;
	}
	return top;
}

fn int main()
{
	uint[] to = mem::alloc_array(uint, NUM_EDGES);
	uint[] wt = mem::alloc_array(uint, NUM_EDGES);
	ulong[] dist = mem::alloc_array(ulong, NUM_NODES);
	defer
	{
		free(to.ptr);
		free(wt.ptr);
		free(dist.ptr);
	}

	ulong rng = 0x123456789abcdef0UL;
	for (uint u = 0; u < NUM_NODES; u++)
	{
		usz base = (usz)u * DEG;
		to[base] = (u + 1 < NUM_NODES) ? (u + 1) : 0;
		wt[base] = (uint)((splitmix64(&rng) % 997UL) + 1UL);
		for (usz k = 1; k < DEG; k++)
		{
			ulong r1 = splitmix64(&rng);
			ulong r2 = splitmix64(&rng);
			to[base + k] = (uint)(r1 % NUM_NODES);
			wt[base + k] = (uint)((r2 % 997UL) + 1UL);
		}
	}

	HeapItem* heap = null;
	defer free(heap);
	usz hcap = 0;
	ulong checksum = 0;
	ulong max_dist = 0;

	for (uint src = 0; src < 3; src++)
	{
		for (uint i = 0; i < NUM_NODES; i++) dist[i] = INF_DIST;
		usz hlen = 0;
		dist[src] = 0;
		heap_push(&heap, &hlen, &hcap, 0, src);

		while (hlen > 0)
		{
			HeapItem cur = heap_pop(heap, &hlen);
			if (cur.dist > dist[cur.node]) continue;
			usz base = (usz)cur.node * DEG;
			for (usz k = 0; k < DEG; k++)
			{
				uint v = to[base + k];
				ulong nd = cur.dist + (ulong)wt[base + k];
				if (nd < dist[v])
				{
					dist[v] = nd;
					heap_push(&heap, &hlen, &hcap, nd, v);
				}
			}
		}

		for (uint i = 0; i < NUM_NODES; i++)
		{
			checksum += dist[i];
			if (dist[i] > max_dist) max_dist = dist[i];
		}
	}

	io::printfn("RESULT=%d %d", checksum, max_dist);
	return 0;
}
