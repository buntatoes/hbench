struct Parser<'a> {
    buf: &'a [u8],
    pos: usize,
    obj_count: i64,
    str_bytes: i64,
    int_sum: i64,
    dec_sum: i64,
    true_count: i64,
}

impl<'a> Parser<'a> {
    fn skip_ws(&mut self) {
        while self.pos < self.buf.len() {
            let c = self.buf[self.pos];
            if c == b' ' || c == b'\n' || c == b'\r' || c == b'\t' {
                self.pos += 1;
            } else {
                break;
            }
        }
    }

    fn parse_string(&mut self) {
        self.pos += 1;
        while self.pos < self.buf.len() {
            let c = self.buf[self.pos];
            self.pos += 1;
            if c == b'"' {
                return;
            }
            if c == b'\\' && self.pos < self.buf.len() {
                self.pos += 1;
                self.str_bytes += 1;
            } else {
                self.str_bytes += 1;
            }
        }
    }

    fn parse_object(&mut self) {
        self.obj_count += 1;
        self.pos += 1;
        self.skip_ws();
        if self.pos < self.buf.len() && self.buf[self.pos] == b'}' {
            self.pos += 1;
            return;
        }
        while self.pos < self.buf.len() {
            self.skip_ws();
            self.parse_string();
            self.skip_ws();
            if self.pos < self.buf.len() && self.buf[self.pos] == b':' {
                self.pos += 1;
            }
            self.parse_value();
            self.skip_ws();
            if self.pos < self.buf.len() && self.buf[self.pos] == b',' {
                self.pos += 1;
            } else if self.pos < self.buf.len() && self.buf[self.pos] == b'}' {
                self.pos += 1;
                return;
            } else {
                return;
            }
        }
    }

    fn parse_array(&mut self) {
        self.pos += 1;
        self.skip_ws();
        if self.pos < self.buf.len() && self.buf[self.pos] == b']' {
            self.pos += 1;
            return;
        }
        while self.pos < self.buf.len() {
            self.parse_value();
            self.skip_ws();
            if self.pos < self.buf.len() && self.buf[self.pos] == b',' {
                self.pos += 1;
            } else if self.pos < self.buf.len() && self.buf[self.pos] == b']' {
                self.pos += 1;
                return;
            } else {
                return;
            }
        }
    }

    fn parse_number(&mut self) {
        let mut sign: i64 = 1;
        if self.pos < self.buf.len() && self.buf[self.pos] == b'-' {
            sign = -1;
            self.pos += 1;
        }
        let mut iv: i64 = 0;
        while self.pos < self.buf.len() {
            let c = self.buf[self.pos];
            if c >= b'0' && c <= b'9' {
                iv = iv * 10 + (c - b'0') as i64;
                self.pos += 1;
            } else {
                break;
            }
        }
        if self.pos < self.buf.len() && self.buf[self.pos] == b'.' {
            self.pos += 1;
            let mut frac: i64 = 0;
            let mut digits = 0;
            while self.pos < self.buf.len() {
                let c = self.buf[self.pos];
                if c >= b'0' && c <= b'9' {
                    if digits < 2 {
                        frac = frac * 10 + (c - b'0') as i64;
                        digits += 1;
                    }
                    self.pos += 1;
                } else {
                    break;
                }
            }
            while digits < 2 {
                frac *= 10;
                digits += 1;
            }
            self.dec_sum += sign * (iv * 100 + frac);
        } else {
            self.int_sum += sign * iv;
        }
    }

    fn parse_value(&mut self) {
        self.skip_ws();
        if self.pos >= self.buf.len() {
            return;
        }
        let c = self.buf[self.pos];
        if c == b'{' {
            self.parse_object();
        } else if c == b'[' {
            self.parse_array();
        } else if c == b'"' {
            self.parse_string();
        } else if c == b't' {
            self.true_count += 1;
            self.pos += 4;
        } else if c == b'f' {
            self.pos += 5;
        } else if c == b'n' {
            self.pos += 4;
        } else {
            self.parse_number();
        }
    }
}

fn append_i64(dst: &mut Vec<u8>, mut v: i64) {
    if v < 0 {
        dst.push(b'-');
        v = -v;
    }
    let mut tmp = [0u8; 32];
    let mut n = 0usize;
    if v == 0 {
        tmp[0] = b'0';
        n = 1;
    } else {
        while v > 0 {
            tmp[n] = b'0' + (v % 10) as u8;
            v /= 10;
            n += 1;
        }
    }
    while n > 0 {
        n -= 1;
        dst.push(tmp[n]);
    }
}

fn main() {
    let count: i64 = 100_000;
    let mut buf = Vec::with_capacity((count as usize) * 128 + 64);
    buf.push(b'[');
    for i in 0..count {
        if i > 0 {
            buf.push(b',');
        }
        buf.extend_from_slice(b"{\"id\":");
        append_i64(&mut buf, i);
        if i % 3 != 0 {
            buf.extend_from_slice(b",\"active\":true,\"score\":");
        } else {
            buf.extend_from_slice(b",\"active\":false,\"score\":");
        }
        append_i64(&mut buf, (i * 17) % 1000);
        buf.push(b'.');
        let frac = (i * 31) % 100;
        if frac < 10 {
            buf.push(b'0');
        }
        append_i64(&mut buf, frac);
        if (i & 1) == 0 {
            buf.extend_from_slice(b",\"tags\":[\"alpha\",");
        } else {
            buf.extend_from_slice(b",\"tags\":[\"gamma\",");
        }
        if (i & 2) == 0 {
            buf.extend_from_slice(b"\"beta\"],\"meta\":{\"x\":");
        } else {
            buf.extend_from_slice(b"\"delta\"],\"meta\":{\"x\":");
        }
        append_i64(&mut buf, (i * 13) % 500);
        buf.extend_from_slice(b",\"y\":");
        append_i64(&mut buf, -((i * 7) % 500));
        buf.extend_from_slice(b"}}");
    }
    buf.push(b']');

    let mut p = Parser {
        buf: &buf,
        pos: 0,
        obj_count: 0,
        str_bytes: 0,
        int_sum: 0,
        dec_sum: 0,
        true_count: 0,
    };
    p.parse_value();
    println!(
        "RESULT={}:{}:{}:{}:{}",
        p.obj_count, p.str_bytes, p.int_sum, p.dec_sum, p.true_count
    );
}
