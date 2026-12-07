const CORPUS_LEN: usize = 16 * 1024 * 1024;
const HASH_SIZE: usize = 65536;
const MAX_DIST: usize = 32767;
const MAX_MATCH: usize = 131;

#[inline]
fn load_u32_le(p: &[u8]) -> u32 {
    (p[0] as u32) | ((p[1] as u32) << 8) | ((p[2] as u32) << 16) | ((p[3] as u32) << 24)
}

#[inline]
fn hash4(v: u32) -> usize {
    (v.wrapping_mul(2654435761) >> 16) as usize
}

fn lz77_compress(src: &[u8], dst: &mut [u8]) -> usize {
    let n = src.len();
    let mut ht = vec![0xFFFF_FFFFu32; HASH_SIZE];
    let mut ip: usize = 0;
    let mut op: usize = 0;
    let mut lit_start: usize = 0;

    while ip + 4 <= n {
        let h = hash4(load_u32_le(&src[ip..]));
        let cand = ht[h];
        ht[h] = ip as u32;

        let mut best_len: usize = 0;
        let mut best_dist: usize = 0;
        if cand != 0xFFFF_FFFF {
            let c = cand as usize;
            if ip > c && (ip - c) <= MAX_DIST {
                let dist = ip - c;
                let max_l = (n - ip).min(MAX_MATCH);
                let mut mlen = 0usize;
                while mlen < max_l && src[c + mlen] == src[ip + mlen] {
                    mlen += 1;
                }
                if mlen >= 4 {
                    best_len = mlen;
                    best_dist = dist;
                }
            }
        }

        if best_len >= 4 {
            while lit_start < ip {
                let chunk = (ip - lit_start).min(128);
                dst[op] = (chunk - 1) as u8;
                op += 1;
                dst[op..op + chunk].copy_from_slice(&src[lit_start..lit_start + chunk]);
                op += chunk;
                lit_start += chunk;
            }
            dst[op] = (128 + (best_len - 4)) as u8;
            dst[op + 1] = (best_dist & 0xFF) as u8;
            dst[op + 2] = ((best_dist >> 8) & 0xFF) as u8;
            op += 3;

            let next_ip = ip + best_len;
            let mut cur = ip + 1;
            while cur < next_ip && cur + 4 <= n {
                ht[hash4(load_u32_le(&src[cur..]))] = cur as u32;
                cur += 1;
            }
            ip = next_ip;
            lit_start = ip;
        } else {
            ip += 1;
        }
    }

    while lit_start < n {
        let chunk = (n - lit_start).min(128);
        dst[op] = (chunk - 1) as u8;
        op += 1;
        dst[op..op + chunk].copy_from_slice(&src[lit_start..lit_start + chunk]);
        op += chunk;
        lit_start += chunk;
    }

    op
}

fn lz77_decompress(src: &[u8], comp_len: usize, dst: &mut [u8]) -> usize {
    let mut ip: usize = 0;
    let mut op: usize = 0;
    while ip < comp_len {
        let tag = src[ip];
        ip += 1;
        if tag < 128 {
            let len = (tag as usize) + 1;
            dst[op..op + len].copy_from_slice(&src[ip..ip + len]);
            ip += len;
            op += len;
        } else {
            let len = ((tag - 128) as usize) + 4;
            let dist = (src[ip] as usize) | ((src[ip + 1] as usize) << 8);
            ip += 2;
            let match_pos = op - dist;
            for k in 0..len {
                dst[op + k] = dst[match_pos + k];
            }
            op += len;
        }
    }
    op
}

fn main() {
    let mut src = vec![0u8; CORPUS_LEN];
    let mut comp = vec![0u8; CORPUS_LEN + CORPUS_LEN / 32 + 64];
    let mut dec = vec![0u8; CORPUS_LEN];

    let phrase = b"GET /api/v2/telemetry/frame?engine=bitters&shader=spirv16&pass=deferred HTTP/1.1\n";
    let mut rng: u64 = 0x123456789ABCDEF0;
    let mut pos: usize = 0;
    while pos < CORPUS_LEN {
        rng = rng.wrapping_add(0x9E3779B97F4A7C15);
        let mut z = rng;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58476D1CE4E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D049BB133111EB);
        z ^= z >> 31;
        if (z & 3) != 0 {
            let take = (CORPUS_LEN - pos).min(phrase.len());
            src[pos..pos + take].copy_from_slice(&phrase[..take]);
            if take > 12 {
                src[pos + 11] = b'0' + (((z >> 4) & 7) as u8);
            }
            pos += take;
        } else {
            let run = (8 + (((z >> 8) & 15) as usize)).min(CORPUS_LEN - pos);
            for k in 0..run {
                src[pos + k] = (((z >> ((k & 7) * 8)) ^ ((pos + k) as u64)) & 0xFF) as u8;
            }
            pos += run;
        }
    }

    let comp_len = lz77_compress(&src, &mut comp);
    let dec_len = lz77_decompress(&comp, comp_len, &mut dec);
    assert!(dec_len == CORPUS_LEN && src == dec);

    let mut h: u64 = 14695981039346656037;
    for &b in &dec {
        h = (h ^ (b as u64)).wrapping_mul(1099511628211);
    }
    println!("RESULT={}:{}", comp_len, h);
}
