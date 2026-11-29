use crate::support::queue::Queue;
use std::{fs, path::Path};

pub fn prepare_task(
    queue: &Queue,
    name: &str,
    task_metadata: Option<&Path>,
) -> (Vec<String>, String) {
    let padding = "x".repeat(980_000);
    let metadata_file = queue.dir.path().join("large-topic.json");
    fs::write(
        &metadata_file,
        serde_json::to_vec(&serde_json::json!({"padding": padding})).unwrap(),
    )
    .unwrap();
    let topics = (0..18)
        .map(|index| format!("large{index}"))
        .collect::<Vec<_>>();
    for topic in &topics {
        queue.topic(topic);
    }

    let mut arguments = vec!["task", "create", name, "--stop"];
    if let Some(path) = task_metadata {
        arguments.extend(["--metafile", path.to_str().unwrap()]);
    }
    for topic in &topics {
        arguments.extend(["-t", topic]);
    }
    queue.call(&arguments);

    // Link empty snapshots before filling metadata, so setup does not write a
    // growing large snapshot for every link. Admission still emits the full event.
    for topic in &topics {
        queue.call(&["topic", topic, "metafile", metadata_file.to_str().unwrap()]);
    }

    (topics, padding)
}
