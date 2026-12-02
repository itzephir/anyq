use anyq_queue_api::{SetTopicCapacity, Topic};
use anyq_queue_dispatch::SetTopicCapacityInteractor;
use anyq_queue_sqlite::Sqlite;
use rusqlite::{Connection, Transaction, params};
use std::time::Instant;

fn insert_task(tx: &Transaction<'_>, name: &str, state: &str, stopped: bool, topics: &[&str]) {
    tx.execute(
        "INSERT INTO tasks(name,state,stopped) VALUES (?1,?2,?3)",
        params![name, state, stopped],
    )
    .unwrap();
    let id = tx.last_insert_rowid();

    for topic in topics {
        tx.execute(
            "INSERT INTO task_topics(task_id,topic_name) VALUES (?1,?2)",
            params![id, topic],
        )
        .unwrap();
    }
}

fn fixture(scenario: &str, queued: usize) -> (tempfile::TempDir, Sqlite) {
    let directory = tempfile::tempdir().unwrap();
    let path = directory.path().join("queue.db");
    let store = Sqlite::open(&path).unwrap();
    let mut connection = Connection::open(path).unwrap();
    let tx = connection.transaction().unwrap();
    tx.execute("INSERT INTO topics(name,capacity) VALUES ('cpu',1)", [])
        .unwrap();
    tx.execute("INSERT INTO topics(name,capacity) VALUES ('repo',1)", [])
        .unwrap();

    if scenario == "shared" {
        insert_task(&tx, "owner", "running", false, &["cpu", "repo"]);
    }

    for index in 0..queued {
        let name = format!("job-{index}");
        if scenario == "independent" {
            let topic = format!("resource-{index}");
            tx.execute("INSERT INTO topics(name,capacity) VALUES (?1,1)", [&topic])
                .unwrap();
            insert_task(&tx, &format!("owner-{index}"), "running", false, &[&topic]);
            insert_task(&tx, &name, "queued", false, &[&topic]);
        } else {
            insert_task(
                &tx,
                &name,
                "queued",
                scenario == "stopped",
                &["cpu", "repo"],
            );
        }
    }

    tx.commit().unwrap();

    (directory, store)
}

fn main() {
    println!("scenario,queued,median_ms");

    for scenario in ["shared", "stopped", "independent"] {
        for queued in [100, 500, 1000] {
            let (_directory, store) = fixture(scenario, queued);
            let mut interactor = SetTopicCapacityInteractor::new(store);
            interactor
                .set_capacity(Topic::new("cpu".into(), 1).unwrap())
                .unwrap();
            let mut samples = Vec::new();

            for _ in 0..5 {
                let started = Instant::now();
                interactor
                    .set_capacity(Topic::new("cpu".into(), 1).unwrap())
                    .unwrap();
                samples.push(started.elapsed());
            }

            samples.sort();
            println!(
                "{scenario},{queued},{:.3}",
                samples[2].as_secs_f64() * 1000.0
            );
        }
    }
}
