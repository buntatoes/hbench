const NUM_NODES: usize = 200_000;
const DEG: usize = 6;
const NUM_EDGES: usize = NUM_NODES * DEG;
const INF_DIST: u64 = 0x3fffffffffffffff;

#[inline]
fn splitmix64(state: &mut u64) -> u64 {
    *state = state.wrapping_add(0x9e3779b97f4a7c15);
    let mut z = *state;
    z = (z ^ (z >> 30)).wrapping_mul(0xbf58476d1ce4e5b9);
    z = (z ^ (z >> 27)).wrapping_mul(0x94d049bb133111eb);
    z ^ (z >> 31)
}

#[derive(Clone, Copy)]
struct HeapItem {
    dist: u64,
    node: u32,
}

fn heap_push(h: &mut Vec<HeapItem>, dist: u64, node: u32) {
    let mut i = h.len();
    h.push(HeapItem { dist, node });
    while i > 0 {
        let p = (i - 1) >> 1;
        if h[p].dist <= dist {
            break;
        }
        h[i] = h[p];
        i = p;
    }
    h[i] = HeapItem { dist, node };
}

fn heap_pop(h: &mut Vec<HeapItem>) -> HeapItem {
    let top = h[0];
    let last = h.pop().unwrap();
    let n = h.len();
    if n > 0 {
        let mut i = 0usize;
        loop {
            let l = (i << 1) + 1;
            if l >= n {
                break;
            }
            let r = l + 1;
            let c = if r < n && h[r].dist < h[l].dist { r } else { l };
            if last.dist <= h[c].dist {
                break;
            }
            h[i] = h[c];
            i = c;
        }
        h[i] = last;
    }
    top
}

fn main() {
    let mut to = vec![0u32; NUM_EDGES];
    let mut wt = vec![0u32; NUM_EDGES];
    let mut dist = vec![INF_DIST; NUM_NODES];

    let mut rng: u64 = 0x123456789abcdef0;
    for u in 0..NUM_NODES {
        let base = u * DEG;
        to[base] = if u + 1 < NUM_NODES { (u + 1) as u32 } else { 0 };
        wt[base] = ((splitmix64(&mut rng) % 997) + 1) as u32;
        for k in 1..DEG {
            let r1 = splitmix64(&mut rng);
            let r2 = splitmix64(&mut rng);
            to[base + k] = (r1 % (NUM_NODES as u64)) as u32;
            wt[base + k] = ((r2 % 997) + 1) as u32;
        }
    }

    let mut heap: Vec<HeapItem> = Vec::with_capacity(1024);
    let mut checksum: u64 = 0;
    let mut max_dist: u64 = 0;

    for src in 0..3u32 {
        dist.fill(INF_DIST);
        heap.clear();
        dist[src as usize] = 0;
        heap_push(&mut heap, 0, src);

        while !heap.is_empty() {
            let cur = heap_pop(&mut heap);
            if cur.dist > dist[cur.node as usize] {
                continue;
            }
            let base = (cur.node as usize) * DEG;
            for k in 0..DEG {
                let v = to[base + k] as usize;
                let nd = cur.dist + wt[base + k] as u64;
                if nd < dist[v] {
                    dist[v] = nd;
                    heap_push(&mut heap, nd, v as u32);
                }
            }
        }

        for &d in &dist {
            checksum = checksum.wrapping_add(d);
            if d > max_dist {
                max_dist = d;
            }
        }
    }

    println!("RESULT={} {}", checksum, max_dist);
}
