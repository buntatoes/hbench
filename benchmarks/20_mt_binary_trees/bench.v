module main

import sync

const min_depth = 4
const max_depth = 16
const rounds = 2
const num_threads = 16

struct Node {
	left  &Node = unsafe { nil }
	right &Node = unsafe { nil }
}

fn make_tree(depth int) &Node {
	if depth > 0 {
		return &Node{
			left:  make_tree(depth - 1)
			right: make_tree(depth - 1)
		}
	}
	return &Node{}
}

fn check_tree(n &Node) i64 {
	if n.left == unsafe { nil } {
		return 1
	}
	return 1 + check_tree(n.left) + check_tree(n.right)
}

fn worker(tid int, mut res []i64, mut wg sync.WaitGroup) {
	defer {
		wg.done()
	}
	mut sum := i64(0)
	for _ in 0 .. rounds {
		for depth := min_depth; depth <= max_depth; depth += 2 {
			iters := (1 << (max_depth - depth + min_depth)) / num_threads
			for _ in 0 .. iters {
				t := make_tree(depth)
				sum += check_tree(t)
			}
		}
	}
	res[tid] = sum
}

fn main() {
	stretch_depth := max_depth + 1
	stretch := make_tree(stretch_depth)
	stretch_check := check_tree(stretch)

	long_lived := make_tree(max_depth)

	mut wg := sync.new_waitgroup()
	mut res := []i64{len: num_threads}
	wg.add(num_threads)
	for t in 0 .. num_threads {
		spawn worker(t, mut res, mut wg)
	}
	wg.wait()

	mut total_check := i64(0)
	for v in res {
		total_check += v
	}

	long_check := check_tree(long_lived)
	println('RESULT=${stretch_check}:${total_check}:${long_check}')
}
