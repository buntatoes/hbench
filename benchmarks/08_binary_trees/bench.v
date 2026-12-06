module main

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

fn main() {
	min_depth := 4
	max_depth := 16
	stretch_depth := max_depth + 1

	stretch := make_tree(stretch_depth)
	stretch_check := check_tree(stretch)

	long_lived := make_tree(max_depth)

	mut total_check := i64(0)
	for depth := min_depth; depth <= max_depth; depth += 2 {
		iterations := 1 << (max_depth - depth + min_depth)
		mut check := i64(0)
		for _ in 0 .. iterations {
			t := make_tree(depth)
			check += check_tree(t)
		}
		total_check += check
	}

	long_check := check_tree(long_lived)
	println('RESULT=${stretch_check}:${total_check}:${long_check}')
}
