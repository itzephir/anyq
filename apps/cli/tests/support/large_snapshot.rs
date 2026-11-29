use crate::support::queue::Queue;
use std::fs;

pub fn create_topics(queue: &Queue) -> (Vec<String>, String) {
    let padding = "x".repeat(980_000);
    let metadata = queue.dir.path().join("large-topic.json");
    fs::write(
        &metadata,
        serde_json::to_vec(&serde_json::json!({"padding": padding})).unwrap(),
    )
    .unwrap();
    let topics = (0..18)
        .map(|index| format!("large{index}"))
        .collect::<Vec<_>>();
    for name in &topics {
        queue.call(&[
            "topic",
            "create",
            name,
            "--metafile",
            metadata.to_str().unwrap(),
        ]);
    }

    (topics, padding)
}
