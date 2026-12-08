const IV: [u32; 8] = [
    0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
    0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19,
];

const MSG_PERM: [usize; 16] = [2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8];

const FLAG_CHUNK_START: u32 = 1;
const FLAG_CHUNK_END: u32 = 2;
const FLAG_PARENT: u32 = 4;
const FLAG_ROOT: u32 = 8;

const THREADS: usize = 16;
const CHUNK_BYTES: usize = 4 * 1024 * 1024;
const NUM_TASKS: usize = 64;

#[inline]
fn load_u32_le(p: &[u8]) -> u32 {
    (p[0] as u32) | ((p[1] as u32) << 8) | ((p[2] as u32) << 16) | ((p[3] as u32) << 24)
}

#[inline]
fn g(st: &mut [u32; 16], a: usize, b: usize, c: usize, d: usize, mx: u32, my: u32) {
    st[a] = st[a].wrapping_add(st[b]).wrapping_add(mx);
    st[d] = (st[d] ^ st[a]).rotate_right(16);
    st[c] = st[c].wrapping_add(st[d]);
    st[b] = (st[b] ^ st[c]).rotate_right(12);
    st[a] = st[a].wrapping_add(st[b]).wrapping_add(my);
    st[d] = (st[d] ^ st[a]).rotate_right(8);
    st[c] = st[c].wrapping_add(st[d]);
    st[b] = (st[b] ^ st[c]).rotate_right(7);
}

fn blake3_compress(
    cv: &[u32; 8],
    block_words: &[u32; 16],
    counter: u64,
    block_len: u32,
    flags: u32,
    out: &mut [u32; 16],
) {
    let mut st = [0u32; 16];
    let mut m = *block_words;
    st[..8].copy_from_slice(cv);
    st[8] = IV[0];
    st[9] = IV[1];
    st[10] = IV[2];
    st[11] = IV[3];
    st[12] = counter as u32;
    st[13] = (counter >> 32) as u32;
    st[14] = block_len;
    st[15] = flags;

    for r in 0..7 {
        g(&mut st, 0, 4, 8,  12, m[0],  m[1]);
        g(&mut st, 1, 5, 9,  13, m[2],  m[3]);
        g(&mut st, 2, 6, 10, 14, m[4],  m[5]);
        g(&mut st, 3, 7, 11, 15, m[6],  m[7]);
        g(&mut st, 0, 5, 10, 15, m[8],  m[9]);
        g(&mut st, 1, 6, 11, 12, m[10], m[11]);
        g(&mut st, 2, 7, 8,  13, m[12], m[13]);
        g(&mut st, 3, 4, 9,  14, m[14], m[15]);
        if r < 6 {
            let mut tmp = [0u32; 16];
            for i in 0..16 {
                tmp[i] = m[MSG_PERM[i]];
            }
            m = tmp;
        }
    }

    for i in 0..8 {
        out[i] = st[i] ^ st[i + 8];
        out[i + 8] = st[i + 8] ^ cv[i];
    }
}

fn hash_chunk_1024(chunk: &[u8], chunk_counter: u64) -> [u32; 8] {
    let mut cv = IV;
    let mut words = [0u32; 16];
    let mut out = [0u32; 16];
    for b in 0..16 {
        let bp = &chunk[b * 64..(b + 1) * 64];
        for i in 0..16 {
            words[i] = load_u32_le(&bp[i * 4..]);
        }
        let mut fl = 0u32;
        if b == 0 {
            fl |= FLAG_CHUNK_START;
        }
        if b == 15 {
            fl |= FLAG_CHUNK_END;
        }
        blake3_compress(&cv, &words, chunk_counter, 64, fl, &mut out);
        cv.copy_from_slice(&out[..8]);
    }
    cv
}

fn run_tasks(buf: &[u8], tasks: Vec<(usize, &mut [u8])>) {
    let mut cv_stack = [[0u32; 8]; 32];
    let mut words = [0u32; 16];
    let mut out = [0u32; 16];

    for (task_id, dst) in tasks {
        let mut stack_len = 0usize;
        let mut local_chunks = 0u64;
        let base_counter = (task_id as u64) * 4096;

        let mut off = 0usize;
        while off < CHUNK_BYTES {
            let mut new_cv = hash_chunk_1024(&buf[off..off + 1024], base_counter + local_chunks);
            local_chunks += 1;
            let mut total_chunks = local_chunks;
            while (total_chunks & 1) == 0 {
                stack_len -= 1;
                words[..8].copy_from_slice(&cv_stack[stack_len]);
                words[8..].copy_from_slice(&new_cv);
                let mut fl = FLAG_PARENT;
                if total_chunks == 4096 && stack_len == 0 {
                    fl |= FLAG_ROOT;
                }
                blake3_compress(&IV, &words, 0, 64, fl, &mut out);
                new_cv.copy_from_slice(&out[..8]);
                total_chunks >>= 1;
            }
            cv_stack[stack_len] = new_cv;
            stack_len += 1;
            off += 1024;
        }

        for i in 0..8 {
            let w = cv_stack[0][i];
            dst[i * 4] = (w & 0xFF) as u8;
            dst[i * 4 + 1] = ((w >> 8) & 0xFF) as u8;
            dst[i * 4 + 2] = ((w >> 16) & 0xFF) as u8;
            dst[i * 4 + 3] = ((w >> 24) & 0xFF) as u8;
        }
    }
}

fn main() {
    let mut buf = vec![0u8; CHUNK_BYTES];
    for i in 0..CHUNK_BYTES {
        buf[i] = (((i * 31 + 17) ^ (i >> 7)) & 0xFF) as u8;
    }

    let mut digests = vec![0u8; NUM_TASKS * 32];
    let mut buckets: Vec<Vec<(usize, &mut [u8])>> = (0..THREADS).map(|_| Vec::new()).collect();
    for (task_id, slot) in digests.chunks_exact_mut(32).enumerate() {
        buckets[task_id % THREADS].push((task_id, slot));
    }

    let buf_ref = &buf;
    std::thread::scope(|s| {
        let handles: Vec<_> = buckets
            .into_iter()
            .map(|tasks| s.spawn(move || run_tasks(buf_ref, tasks)))
            .collect();
        for h in handles {
            h.join().unwrap();
        }
    });

    let mut xor_d = [0u8; 32];
    let mut fnv: u64 = 14695981039346656037;
    for t in 0..NUM_TASKS {
        for k in 0..32 {
            let b = digests[t * 32 + k];
            xor_d[k] ^= b;
            fnv = (fnv ^ (b as u64)).wrapping_mul(1099511628211);
        }
    }

    print!("RESULT=");
    for b in &xor_d {
        print!("{:02x}", b);
    }
    println!(":{}", fnv);
}
