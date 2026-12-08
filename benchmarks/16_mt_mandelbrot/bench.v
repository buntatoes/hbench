module main

import sync

const width = u64(4096)
const height = u64(4096)
const max_iter = 256
const num_threads = 16

struct WorkerOut {
mut:
	inside u64
	iters  u64
	hash   u64
}

fn worker(tid int, ip &u8, mut outs []WorkerOut, mut wg sync.WaitGroup) {
	defer {
		wg.done()
	}
	row_bytes := width >> 3
	inv_w := 2.0 / f64(width)
	inv_h := 2.0 / f64(height)
	mut inside := u64(0)
	mut total_iters := u64(0)
	mut xor_hash := u64(0)

	unsafe {
		for y := u64(tid); y < height; y += u64(num_threads) {
			ci := f64(y) * inv_h - 1.0
			row_off := y * row_bytes
			mut byte_acc := u8(0)
			mut rh := u64(14695981039346656037) ^ ((y + 1) * u64(0x9E3779B97F4A7C15))
			for x := u64(0); x < width; x++ {
				cr := f64(x) * inv_w - 1.5
				mut zr := 0.0
				mut zi := 0.0
				mut iter := 0
				for iter < max_iter {
					zr2 := zr * zr
					zi2 := zi * zi
					if zr2 + zi2 > 4.0 {
						break
					}
					zi = 2.0 * zr * zi + ci
					zr = zr2 - zi2 + cr
					iter++
				}
				total_iters += u64(iter)
				byte_acc <<= 1
				if iter == max_iter {
					byte_acc |= 1
					inside++
				}
				if (x & 7) == 7 {
					ip[row_off + (x >> 3)] = byte_acc
					rh = (rh ^ u64(byte_acc)) * u64(1099511628211)
					byte_acc = 0
				}
			}
			xor_hash ^= rh
		}
	}

	outs[tid].inside = inside
	outs[tid].iters = total_iters
	outs[tid].hash = xor_hash
}

fn main() {
	row_bytes := width >> 3
	total := row_bytes * height
	mut img := []u8{len: int(total)}
	mut outs := []WorkerOut{len: num_threads}
	mut wg := sync.new_waitgroup()
	wg.add(num_threads)

	unsafe {
		ip := &u8(img.data)
		for tid in 0 .. num_threads {
			spawn worker(tid, ip, mut outs, mut wg)
		}
	}
	wg.wait()

	mut inside := u64(0)
	mut iters := u64(0)
	mut hash := u64(0)
	for i in 0 .. num_threads {
		inside += outs[i].inside
		iters += outs[i].iters
		hash ^= outs[i].hash
	}
	println('RESULT=${inside}:${iters}:${hash}')
}
