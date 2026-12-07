module bench;

import std::io;

struct Parser
{
	char* buf;
	usz len;
	usz pos;
	long obj_count;
	long str_bytes;
	long int_sum;
	long dec_sum;
	long true_count;
}

fn void Parser.skip_ws(&self)
{
	while (self.pos < self.len)
	{
		char c = self.buf[self.pos];
		if (c == ' ' || c == '\n' || c == '\r' || c == '\t')
		{
			self.pos++;
		}
		else
		{
			break;
		}
	}
}

fn void Parser.parse_string(&self)
{
	self.pos++; // opening '"'
	while (self.pos < self.len)
	{
		char c = self.buf[self.pos++];
		if (c == '"') return;
		if (c == '\\' && self.pos < self.len)
		{
			self.pos++;
			self.str_bytes++;
		}
		else
		{
			self.str_bytes++;
		}
	}
}

fn void Parser.parse_object(&self)
{
	self.obj_count++;
	self.pos++; // '{'
	self.skip_ws();
	if (self.pos < self.len && self.buf[self.pos] == '}')
	{
		self.pos++;
		return;
	}
	while (self.pos < self.len)
	{
		self.skip_ws();
		self.parse_string();
		self.skip_ws();
		if (self.pos < self.len && self.buf[self.pos] == ':') self.pos++;
		self.parse_value();
		self.skip_ws();
		if (self.pos < self.len && self.buf[self.pos] == ',')
		{
			self.pos++;
		}
		else if (self.pos < self.len && self.buf[self.pos] == '}')
		{
			self.pos++;
			return;
		}
		else
		{
			return;
		}
	}
}

fn void Parser.parse_array(&self)
{
	self.pos++; // '['
	self.skip_ws();
	if (self.pos < self.len && self.buf[self.pos] == ']')
	{
		self.pos++;
		return;
	}
	while (self.pos < self.len)
	{
		self.parse_value();
		self.skip_ws();
		if (self.pos < self.len && self.buf[self.pos] == ',')
		{
			self.pos++;
		}
		else if (self.pos < self.len && self.buf[self.pos] == ']')
		{
			self.pos++;
			return;
		}
		else
		{
			return;
		}
	}
}

fn void Parser.parse_number(&self)
{
	long sign = 1;
	if (self.pos < self.len && self.buf[self.pos] == '-')
	{
		sign = -1;
		self.pos++;
	}
	long iv = 0;
	while (self.pos < self.len)
	{
		char c = self.buf[self.pos];
		if (c >= '0' && c <= '9')
		{
			iv = iv * 10 + (long)(c - '0');
			self.pos++;
		}
		else
		{
			break;
		}
	}
	if (self.pos < self.len && self.buf[self.pos] == '.')
	{
		self.pos++;
		long frac = 0;
		int digits = 0;
		while (self.pos < self.len)
		{
			char c = self.buf[self.pos];
			if (c >= '0' && c <= '9')
			{
				if (digits < 2)
				{
					frac = frac * 10 + (long)(c - '0');
					digits++;
				}
				self.pos++;
			}
			else
			{
				break;
			}
		}
		while (digits < 2)
		{
			frac *= 10;
			digits++;
		}
		self.dec_sum += sign * (iv * 100 + frac);
	}
	else
	{
		self.int_sum += sign * iv;
	}
}

fn void Parser.parse_value(&self)
{
	self.skip_ws();
	if (self.pos >= self.len) return;
	char c = self.buf[self.pos];
	if (c == '{')
	{
		self.parse_object();
	}
	else if (c == '[')
	{
		self.parse_array();
	}
	else if (c == '"')
	{
		self.parse_string();
	}
	else if (c == 't')
	{
		self.true_count++;
		self.pos += 4;
	}
	else if (c == 'f')
	{
		self.pos += 5;
	}
	else if (c == 'n')
	{
		self.pos += 4;
	}
	else
	{
		self.parse_number();
	}
}

fn usz append_str(char* dst, usz pos, String s) @inline
{
	foreach (c : s) dst[pos++] = c;
	return pos;
}

fn usz append_i64(char* dst, usz pos, long v)
{
	if (v < 0)
	{
		dst[pos++] = '-';
		v = -v;
	}
	char[32] tmp;
	usz n = 0;
	if (v == 0)
	{
		tmp[n++] = '0';
	}
	else
	{
		while (v > 0)
		{
			tmp[n++] = (char)('0' + (v % 10));
			v /= 10;
		}
	}
	while (n > 0) dst[pos++] = tmp[--n];
	return pos;
}

fn int main()
{
	const long COUNT = 100_000;
	usz cap = (usz)COUNT * 128 + 64;
	char[] buf = mem::alloc_array(char, (sz)cap);
	defer free(buf.ptr);

	usz pos = 0;
	buf[pos++] = '[';
	for (long i = 0; i < COUNT; i++)
	{
		if (i > 0) buf[pos++] = ',';
		pos = append_str(buf.ptr, pos, "{\"id\":");
		pos = append_i64(buf.ptr, pos, i);
		pos = append_str(buf.ptr, pos, (i % 3 != 0) ? ",\"active\":true,\"score\":" : ",\"active\":false,\"score\":");
		pos = append_i64(buf.ptr, pos, (i * 17) % 1000);
		buf[pos++] = '.';
		long frac = (i * 31) % 100;
		if (frac < 10) buf[pos++] = '0';
		pos = append_i64(buf.ptr, pos, frac);
		pos = append_str(buf.ptr, pos, ((i & 1) == 0) ? ",\"tags\":[\"alpha\"," : ",\"tags\":[\"gamma\",");
		pos = append_str(buf.ptr, pos, ((i & 2) == 0) ? "\"beta\"],\"meta\":{\"x\":" : "\"delta\"],\"meta\":{\"x\":");
		pos = append_i64(buf.ptr, pos, (i * 13) % 500);
		pos = append_str(buf.ptr, pos, ",\"y\":");
		pos = append_i64(buf.ptr, pos, -((i * 7) % 500));
		pos = append_str(buf.ptr, pos, "}}");
	}
	buf[pos++] = ']';

	Parser p = { .buf = buf.ptr, .len = pos };
	p.parse_value();

	io::printfn("RESULT=%d:%d:%d:%d:%d", p.obj_count, p.str_bytes, p.int_sum, p.dec_sum, p.true_count);
	return 0;
}
