use crate::support::queue::Queue;
use std::fs;

pub fn new_queue() -> Queue {
    let queue = Queue::new();
    let plugins = queue.dir.path().join(".anyq/plugins");
    fs::create_dir_all(&plugins).unwrap();
    for (name, executable) in [
        ("shell", env!("CARGO_BIN_EXE_anyq-shell")),
        ("timeout", env!("CARGO_BIN_EXE_anyq-timeout")),
    ] {
        fs::copy(
            executable,
            plugins.join(format!("{name}{}", std::env::consts::EXE_SUFFIX)),
        )
        .unwrap();
    }

    queue
}
