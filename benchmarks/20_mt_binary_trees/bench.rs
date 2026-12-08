const MIN_DEPTH: i32 = 4;
const MAX_DEPTH: i32 = 16;
const ROUNDS: i32 = 2;
const THREADS: usize = 16;

struct Node {
    left: Option<Box<Node>>,
    right: Option<Box<Node>>,
}

fn make_tree(depth: i32) -> Box<Node> {
    if depth > 0 {
        Box::new(Node {
            left: Some(make_tree(depth - 1)),
            right: Some(make_tree(depth - 1)),
        })
    } else {
        Box::new(Node {
            left: None,
            right: None,
        })
    }
}

fn check_tree(n: &Node) -> i64 {
    match (&n.left, &n.right) {
        (Some(l), Some(r)) => 1 + check_tree(l) + check_tree(r),
        _ => 1,
    }
}

fn worker_run() -> i64 {
    let mut sum: i64 = 0;
    for _ in 0..ROUNDS {
        let mut depth = MIN_DEPTH;
        while depth <= MAX_DEPTH {
            let iters = (1 << (MAX_DEPTH - depth + MIN_DEPTH)) / (THREADS as i32);
            for _ in 0..iters {
                let t = make_tree(depth);
                sum += check_tree(&t);
            }
            depth += 2;
        }
    }
    sum
}

fn main() {
    let stretch_depth = MAX_DEPTH + 1;
    let stretch = make_tree(stretch_depth);
    let stretch_check = check_tree(&stretch);
    drop(stretch);

    let long_lived = make_tree(MAX_DEPTH);

    let mut total_check: i64 = 0;
    std::thread::scope(|s| {
        let handles: Vec<_> = (0..THREADS)
            .map(|_| s.spawn(worker_run))
            .collect();
        for h in handles {
            total_check += h.join().unwrap();
        }
    });

    let long_check = check_tree(&long_lived);
    drop(long_lived);

    println!("RESULT={}:{}:{}", stretch_check, total_check, long_check);
}
