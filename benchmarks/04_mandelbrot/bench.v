module main

fn run_mandelbrot(w u64, h u64, max_iter int) (u64, u64) {
	row_bytes := w >> 3
	total := row_bytes * h
	mut img := []u8{len: int(total)}

	unsafe {
		ip := &u8(img.data)
		mut inside := u64(0)
		inv_w := 2.0 / f64(w)
		inv_h := 2.0 / f64(h)

		for y := u64(0); y < h; y++ {
			ci := f64(y) * inv_h - 1.0
			row_off := y * row_bytes
			mut byte_acc := u8(0)
			for x := u64(0); x < w; x++ {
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
				byte_acc <<= 1
				if iter == max_iter {
					byte_acc |= 1
					inside++
				}
				if (x & 7) == 7 {
					ip[row_off + (x >> 3)] = byte_acc
					byte_acc = 0
				}
			}
		}

		mut hash := u64(14695981039346656037)
		for i := u64(0); i < total; i++ {
			hash = (hash ^ u64(ip[i])) * u64(1099511628211)
		}
		return inside, hash
	}
}

fn main() {
	inside, hash := run_mandelbrot(2048, 2048, 256)
	println('RESULT=${inside}:${hash}')
}
