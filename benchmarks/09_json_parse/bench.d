import core.stdc.stdio : printf;
import core.stdc.stdlib : malloc, free, abort;

struct Parser {
    const(ubyte)* buf;
    size_t len;
    size_t pos;
    long objCount;
    long strBytes;
    long intSum;
    long decSum;
    long trueCount;

    void skipWs() @nogc nothrow {
        while (pos < len) {
            ubyte c = buf[pos];
            if (c == ' ' || c == '\n' || c == '\r' || c == '\t') {
                pos++;
            } else {
                break;
            }
        }
    }

    void parseString() @nogc nothrow {
        pos++;
        while (pos < len) {
            ubyte c = buf[pos++];
            if (c == '"') return;
            if (c == '\\' && pos < len) {
                pos++;
                strBytes++;
            } else {
                strBytes++;
            }
        }
    }

    void parseObject() @nogc nothrow {
        objCount++;
        pos++;
        skipWs();
        if (pos < len && buf[pos] == '}') {
            pos++;
            return;
        }
        while (pos < len) {
            skipWs();
            parseString();
            skipWs();
            if (pos < len && buf[pos] == ':') pos++;
            parseValue();
            skipWs();
            if (pos < len && buf[pos] == ',') {
                pos++;
            } else if (pos < len && buf[pos] == '}') {
                pos++;
                return;
            } else {
                return;
            }
        }
    }

    void parseArray() @nogc nothrow {
        pos++;
        skipWs();
        if (pos < len && buf[pos] == ']') {
            pos++;
            return;
        }
        while (pos < len) {
            parseValue();
            skipWs();
            if (pos < len && buf[pos] == ',') {
                pos++;
            } else if (pos < len && buf[pos] == ']') {
                pos++;
                return;
            } else {
                return;
            }
        }
    }

    void parseNumber() @nogc nothrow {
        long sign = 1;
        if (pos < len && buf[pos] == '-') {
            sign = -1;
            pos++;
        }
        long iv = 0;
        while (pos < len) {
            ubyte c = buf[pos];
            if (c >= '0' && c <= '9') {
                iv = iv * 10 + cast(long)(c - '0');
                pos++;
            } else {
                break;
            }
        }
        if (pos < len && buf[pos] == '.') {
            pos++;
            long frac = 0;
            int digits = 0;
            while (pos < len) {
                ubyte c = buf[pos];
                if (c >= '0' && c <= '9') {
                    if (digits < 2) {
                        frac = frac * 10 + cast(long)(c - '0');
                        digits++;
                    }
                    pos++;
                } else {
                    break;
                }
            }
            while (digits < 2) {
                frac *= 10;
                digits++;
            }
            decSum += sign * (iv * 100 + frac);
        } else {
            intSum += sign * iv;
        }
    }

    void parseValue() @nogc nothrow {
        skipWs();
        if (pos >= len) return;
        ubyte c = buf[pos];
        if (c == '{') {
            parseObject();
        } else if (c == '[') {
            parseArray();
        } else if (c == '"') {
            parseString();
        } else if (c == 't') {
            trueCount++;
            pos += 4;
        } else if (c == 'f') {
            pos += 5;
        } else if (c == 'n') {
            pos += 4;
        } else {
            parseNumber();
        }
    }
}

size_t appendStr(ubyte* dst, size_t pos, string s) @nogc nothrow {
    foreach (c; s) dst[pos++] = cast(ubyte)c;
    return pos;
}

size_t appendI64(ubyte* dst, size_t pos, long v) @nogc nothrow {
    if (v < 0) {
        dst[pos++] = '-';
        v = -v;
    }
    ubyte[32] tmp = void;
    size_t n = 0;
    if (v == 0) {
        tmp[n++] = '0';
    } else {
        while (v > 0) {
            tmp[n++] = cast(ubyte)('0' + (v % 10));
            v /= 10;
        }
    }
    while (n > 0) dst[pos++] = tmp[--n];
    return pos;
}

int main() {
    enum long count = 100_000;
    size_t cap = cast(size_t)count * 128 + 64;
    ubyte* buf = cast(ubyte*)malloc(cap);
    if (buf is null) abort();

    size_t pos = 0;
    buf[pos++] = '[';
    for (long i = 0; i < count; i++) {
        if (i > 0) buf[pos++] = ',';
        pos = appendStr(buf, pos, `{"id":`);
        pos = appendI64(buf, pos, i);
        pos = appendStr(buf, pos, (i % 3 != 0) ? `,"active":true,"score":` : `,"active":false,"score":`);
        pos = appendI64(buf, pos, (i * 17) % 1000);
        buf[pos++] = '.';
        long frac = (i * 31) % 100;
        if (frac < 10) buf[pos++] = '0';
        pos = appendI64(buf, pos, frac);
        pos = appendStr(buf, pos, ((i & 1) == 0) ? `,"tags":["alpha",` : `,"tags":["gamma",`);
        pos = appendStr(buf, pos, ((i & 2) == 0) ? `"beta"],"meta":{"x":` : `"delta"],"meta":{"x":`);
        pos = appendI64(buf, pos, (i * 13) % 500);
        pos = appendStr(buf, pos, `,"y":`);
        pos = appendI64(buf, pos, -((i * 7) % 500));
        pos = appendStr(buf, pos, `}}`);
    }
    buf[pos++] = ']';

    Parser p = Parser(buf, pos, 0, 0, 0, 0, 0, 0);
    p.parseValue();

    printf("RESULT=%lld:%lld:%lld:%lld:%lld\n", p.objCount, p.strBytes, p.intSum, p.decSum, p.trueCount);
    free(buf);
    return 0;
}
