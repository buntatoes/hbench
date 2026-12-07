const IV: [u32; 8] = [
    0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
    0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19,
];
const MSG_PERM: [usize; 16] = [2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8];

const FLAG_CHUNK_START: u32 = 1;
const FLAG_CHUNK_END: u32 = 2;
const FLAG_PARENT: u32 = 4;
const FLAG_ROOT: u32 = 8;

#[inline]
fn load_u32_le(p: &[u8]) -> u32 {
    (p[0] as u32) | ((p[1] as u32) << 8) | ((p[2] as u32) << 16) | ((p[3] as u32) << 24)
}

#[inline]
fn g_fn(st: &mut [u32; 16], a: usize, b: usize, c: usize, d: usize, mx: u32, my: u32) {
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
) -> [u32; 16] {
    let mut st = [
        cv[0], cv[1], cv[2], cv[3], cv[4], cv[5], cv[6], cv[7],
        IV[0], IV[1], IV[2], IV[3],
        counter as u32, (counter >> 32) as u32, block_len, flags,
    ];
    let mut m = *block_words;

    for r in 0..7 {
        g_fn(&mut st, 0, 4, 8,  12, m[0],  m[1]);
        g_fn(&mut st, 1, 5, 9,  13, m[2],  m[3]);
        g_fn(&mut st, 2, 6, 10, 14, m[4],  m[5]);
        g_fn(&mut st, 3, 7, 11, 15, m[6],  m[7]);
        g_fn(&mut st, 0, 5, 10, 15, m[8],  m[9]);
        g_fn(&mut st, 1, 6, 11, 12, m[10], m[11]);
        g_fn(&mut st, 2, 7, 8,  13, m[12], m[13]);
        g_fn(&mut st, 3, 4, 9,  14, m[14], m[15]);
        if r < 6 {
            let mut tmp = [0u32; 16];
            for i in 0..16 {
                tmp[i] = m[MSG_PERM[i]];
            }
            m = tmp;
        }
    }

    let mut out = [0u32; 16];
    for i in 0..8 {
        out[i] = st[i] ^ st[i + 8];
        out[i + 8] = st[i + 8] ^ cv[i];
    }
    out
}

fn hash_chunk_1024(chunk: &[u8], chunk_counter: u64) -> [u32; 8] {
    let mut cv = IV;
    let mut words = [0u32; 16];
    for b in 0..16 {
        let bp = &chunk[b * 64..(b + 1) * 64];
        for i in 0..16 {
            words[i] = load_u32_le(&bp[i * 4..]);
        }
        let mut fl = 0u32;
        if b == 0 { fl |= FLAG_CHUNK_START; }
        if b == 15 { fl |= FLAG_CHUNK_END; }
        let out = blake3_compress(&cv, &words, chunk_counter, 64, fl);
        cv.copy_from_slice(&out[..8]);
    }
    cv
}

fn main() {
    let buf_len = 1_048_576usize;
    let mut buf = vec![0u8; buf_len];
    for i in 0..buf_len {
        buf[i] = (((i.wrapping_mul(31).wrapping_add(17)) ^ (i >> 7)) & 0xFF) as u8;
    }

    let mut cv_stack = [[0u32; 8]; 54];
    let mut stack_len = 0usize;
    let mut chunk_counter = 0u64;

    for _ in 0..128 {
        let mut off = 0usize;
        while off < buf_len {
            let mut new_cv = hash_chunk_1024(&buf[off..off + 1024], chunk_counter);
            chunk_counter += 1;
            let mut total_chunks = chunk_counter;
            while (total_chunks & 1) == 0 {
                stack_len -= 1;
                let mut words = [0u32; 16];
                words[..8].copy_from_slice(&cv_stack[stack_len]);
                words[8..].copy_from_slice(&new_cv);
                let mut fl = FLAG_PARENT;
                if total_chunks == 131_072 && stack_len == 0 {
                    fl |= FLAG_ROOT;
                }
                let out = blake3_compress(&IV, &words, 0, 64, fl);
                new_cv.copy_from_slice(&out[..8]);
                total_chunks >>= 1;
            }
            cv_stack[stack_len] = new_cv;
            stack_len += 1;
            off += 1024;
        }
    }

    print!("RESULT=");
    for i in 0..8 {
        let w = cv_stack[0][i];
        print!(
            "{:02x}{:02x}{:02x}{:02x}",
            w & 0xFF,
            (w >> 8) & 0xFF,
            (w >> 16) & 0xFF,
            (w >> 24) & 0xFF
        );
    }
    println!();
}
