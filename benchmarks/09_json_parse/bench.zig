const std = @import("std");

const Parser = struct {
    buf: []const u8,
    pos: usize,
    obj_count: i64,
    str_bytes: i64,
    int_sum: i64,
    dec_sum: i64,
    true_count: i64,

    fn skipWs(self: *Parser) void {
        while (self.pos < self.buf.len) {
            const c = self.buf[self.pos];
            if (c == ' ' or c == '\n' or c == '\r' or c == '\t') {
                self.pos += 1;
            } else {
                break;
            }
        }
    }

    fn parseString(self: *Parser) void {
        self.pos += 1;
        while (self.pos < self.buf.len) {
            const c = self.buf[self.pos];
            self.pos += 1;
            if (c == '"') return;
            if (c == '\\' and self.pos < self.buf.len) {
                self.pos += 1;
                self.str_bytes += 1;
            } else {
                self.str_bytes += 1;
            }
        }
    }

    fn parseObject(self: *Parser) void {
        self.obj_count += 1;
        self.pos += 1;
        self.skipWs();
        if (self.pos < self.buf.len and self.buf[self.pos] == '}') {
            self.pos += 1;
            return;
        }
        while (self.pos < self.buf.len) {
            self.skipWs();
            self.parseString();
            self.skipWs();
            if (self.pos < self.buf.len and self.buf[self.pos] == ':') self.pos += 1;
            self.parseValue();
            self.skipWs();
            if (self.pos < self.buf.len and self.buf[self.pos] == ',') {
                self.pos += 1;
            } else if (self.pos < self.buf.len and self.buf[self.pos] == '}') {
                self.pos += 1;
                return;
            } else {
                return;
            }
        }
    }

    fn parseArray(self: *Parser) void {
        self.pos += 1;
        self.skipWs();
        if (self.pos < self.buf.len and self.buf[self.pos] == ']') {
            self.pos += 1;
            return;
        }
        while (self.pos < self.buf.len) {
            self.parseValue();
            self.skipWs();
            if (self.pos < self.buf.len and self.buf[self.pos] == ',') {
                self.pos += 1;
            } else if (self.pos < self.buf.len and self.buf[self.pos] == ']') {
                self.pos += 1;
                return;
            } else {
                return;
            }
        }
    }

    fn parseNumber(self: *Parser) void {
        var sign: i64 = 1;
        if (self.pos < self.buf.len and self.buf[self.pos] == '-') {
            sign = -1;
            self.pos += 1;
        }
        var iv: i64 = 0;
        while (self.pos < self.buf.len) {
            const c = self.buf[self.pos];
            if (c >= '0' and c <= '9') {
                iv = iv * 10 + @as(i64, c - '0');
                self.pos += 1;
            } else {
                break;
            }
        }
        if (self.pos < self.buf.len and self.buf[self.pos] == '.') {
            self.pos += 1;
            var frac: i64 = 0;
            var digits: i32 = 0;
            while (self.pos < self.buf.len) {
                const c = self.buf[self.pos];
                if (c >= '0' and c <= '9') {
                    if (digits < 2) {
                        frac = frac * 10 + @as(i64, c - '0');
                        digits += 1;
                    }
                    self.pos += 1;
                } else {
                    break;
                }
            }
            while (digits < 2) : (digits += 1) {
                frac *= 10;
            }
            self.dec_sum += sign * (iv * 100 + frac);
        } else {
            self.int_sum += sign * iv;
        }
    }

    fn parseValue(self: *Parser) void {
        self.skipWs();
        if (self.pos >= self.buf.len) return;
        const c = self.buf[self.pos];
        if (c == '{') {
            self.parseObject();
        } else if (c == '[') {
            self.parseArray();
        } else if (c == '"') {
            self.parseString();
        } else if (c == 't') {
            self.true_count += 1;
            self.pos += 4;
        } else if (c == 'f') {
            self.pos += 5;
        } else if (c == 'n') {
            self.pos += 4;
        } else {
            self.parseNumber();
        }
    }
};

fn appendStr(dst: []u8, pos: usize, s: []const u8) usize {
    @memcpy(dst[pos .. pos + s.len], s);
    return pos + s.len;
}

fn appendI64(dst: []u8, pos_in: usize, v_in: i64) usize {
    var pos = pos_in;
    var v = v_in;
    if (v < 0) {
        dst[pos] = '-';
        pos += 1;
        v = -v;
    }
    var tmp: [32]u8 = undefined;
    var n: usize = 0;
    if (v == 0) {
        tmp[0] = '0';
        n = 1;
    } else {
        while (v > 0) {
            tmp[n] = @as(u8, @intCast(@rem(v, 10))) + '0';
            n += 1;
            v = @divTrunc(v, 10);
        }
    }
    while (n > 0) {
        n -= 1;
        dst[pos] = tmp[n];
        pos += 1;
    }
    return pos;
}

pub fn main() !void {
    const alloc = std.heap.smp_allocator;
    const count: i64 = 100_000;
    const cap: usize = @as(usize, @intCast(count)) * 128 + 64;
    const buf = try alloc.alloc(u8, cap);
    defer alloc.free(buf);

    var pos: usize = 0;
    buf[pos] = '[';
    pos += 1;
    var i: i64 = 0;
    while (i < count) : (i += 1) {
        if (i > 0) {
            buf[pos] = ',';
            pos += 1;
        }
        pos = appendStr(buf, pos, "{\"id\":");
        pos = appendI64(buf, pos, i);
        pos = appendStr(buf, pos, if (@rem(i, 3) != 0) ",\"active\":true,\"score\":" else ",\"active\":false,\"score\":");
        pos = appendI64(buf, pos, @rem(i * 17, 1000));
        buf[pos] = '.';
        pos += 1;
        const frac = @rem(i * 31, 100);
        if (frac < 10) {
            buf[pos] = '0';
            pos += 1;
        }
        pos = appendI64(buf, pos, frac);
        pos = appendStr(buf, pos, if ((i & 1) == 0) ",\"tags\":[\"alpha\"," else ",\"tags\":[\"gamma\",");
        pos = appendStr(buf, pos, if ((i & 2) == 0) "\"beta\"],\"meta\":{\"x\":" else "\"delta\"],\"meta\":{\"x\":");
        pos = appendI64(buf, pos, @rem(i * 13, 500));
        pos = appendStr(buf, pos, ",\"y\":");
        pos = appendI64(buf, pos, -@rem(i * 7, 500));
        pos = appendStr(buf, pos, "}}");
    }
    buf[pos] = ']';
    pos += 1;

    var p = Parser{
        .buf = buf[0..pos],
        .pos = 0,
        .obj_count = 0,
        .str_bytes = 0,
        .int_sum = 0,
        .dec_sum = 0,
        .true_count = 0,
    };
    p.parseValue();

    var out: [192]u8 = undefined;
    const line = try std.fmt.bufPrint(&out, "RESULT={d}:{d}:{d}:{d}:{d}\n", .{
        p.obj_count, p.str_bytes, p.int_sum, p.dec_sum, p.true_count,
    });
    try std.Io.File.stdout().writeStreamingAll(std.Io.Threaded.global_single_threaded.io(), line);
}
