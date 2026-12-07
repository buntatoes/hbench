module bench;

import std::io;

struct HashMap
{
	ulong* keys;
	ulong* vals;
	char* states;
	usz cap;
	usz count;
	usz used;
}

fn ulong mix64(ulong x) @inline
{
	x += 0x9E3779B97F4A7C15UL;
	x = (x ^ (x >> 30)) * 0xBF58476D1CE4E5B9UL;
	x = (x ^ (x >> 27)) * 0x94D049BB133111EBUL;
	return x ^ (x >> 31);
}

fn void HashMap.alloc(&self, usz cap)
{
	self.keys = mem::alloc_array(ulong, (sz)cap).ptr;
	self.vals = mem::alloc_array(ulong, (sz)cap).ptr;
	self.states = mem::new_array(char, (sz)cap).ptr;
	self.cap = cap;
	self.count = 0;
	self.used = 0;
}

fn void HashMap.free_mem(&self)
{
	free(self.keys);
	free(self.vals);
	free(self.states);
}

fn void HashMap.rehash(&self, usz new_cap)
{
	ulong* ok = self.keys;
	ulong* ov = self.vals;
	char* os = self.states;
	usz ocap = self.cap;
	self.alloc(new_cap);
	for (usz i = 0; i < ocap; i++)
	{
		if (os[i] == 1)
		{
			self.put(ok[i], ov[i]);
		}
	}
	free(ok);
	free(ov);
	free(os);
}

fn void HashMap.put(&self, ulong key, ulong val)
{
	if ((self.used + 1) * 10 >= self.cap * 7)
	{
		usz next_cap = (self.count * 2 < self.cap) ? self.cap : (self.cap * 2);
		self.rehash(next_cap);
	}
	usz mask = self.cap - 1;
	usz idx = (usz)(mix64(key) & mask);
	usz first_tomb = usz::max;
	while (true)
	{
		char st = self.states[idx];
		if (st == 0)
		{
			usz target = (first_tomb != usz::max) ? first_tomb : idx;
			if (first_tomb == usz::max) self.used++;
			self.keys[target] = key;
			self.vals[target] = val;
			self.states[target] = 1;
			self.count++;
			return;
		}
		if (st == 1 && self.keys[idx] == key)
		{
			self.vals[idx] = val;
			return;
		}
		if (st == 2 && first_tomb == usz::max)
		{
			first_tomb = idx;
		}
		idx = (idx + 1) & mask;
	}
}

fn bool HashMap.get(&self, ulong key, ulong* out)
{
	usz mask = self.cap - 1;
	usz idx = (usz)(mix64(key) & mask);
	while (true)
	{
		char st = self.states[idx];
		if (st == 0) return false;
		if (st == 1 && self.keys[idx] == key)
		{
			*out = self.vals[idx];
			return true;
		}
		idx = (idx + 1) & mask;
	}
}

fn bool HashMap.del(&self, ulong key)
{
	usz mask = self.cap - 1;
	usz idx = (usz)(mix64(key) & mask);
	while (true)
	{
		char st = self.states[idx];
		if (st == 0) return false;
		if (st == 1 && self.keys[idx] == key)
		{
			self.states[idx] = 2;
			self.count--;
			return true;
		}
		idx = (idx + 1) & mask;
	}
}

fn int main()
{
	HashMap m;
	m.alloc(16);
	defer m.free_mem();

	for (ulong i = 0; i < 1_500_000UL; i++)
	{
		m.put(mix64(i + 1UL), i * 3UL + 7UL);
	}
	for (ulong i = 0; i < 500_000UL; i++)
	{
		m.del(mix64(i + 1UL));
	}
	for (ulong i = 1_500_000UL; i < 2_000_000UL; i++)
	{
		m.put(mix64(i + 1UL), i * 3UL + 7UL);
	}

	ulong found = 0;
	ulong vsum = 0;
	for (ulong i = 0; i < 2_000_000UL; i++)
	{
		ulong v = 0;
		if (m.get(mix64(i + 1UL), &v))
		{
			found++;
			vsum += v;
		}
	}

	io::printfn("RESULT=%d:%d:%d", m.count, found, vsum);
	return 0;
}
