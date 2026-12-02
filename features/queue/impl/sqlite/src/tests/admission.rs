use super::*;
use rusqlite::trace::{TraceEvent, TraceEventCodes};
use std::{
    cell::{Cell, RefCell},
    collections::BTreeMap,
    sync::atomic::{AtomicBool, Ordering},
};

thread_local! {
    static SELECTS: Cell<usize> = const { Cell::new(0) };
    static CANCEL_ON_READ: RefCell<Option<(String, Arc<AtomicBool>)>> = const { RefCell::new(None) };
}

fn trace(event: TraceEvent<'_>) {
    match event {
        TraceEvent::Stmt(_, sql) if sql.trim_start().starts_with("SELECT") => {
            SELECTS.set(SELECTS.get() + 1);
        }
        TraceEvent::Row(statement) => CANCEL_ON_READ.with(|target| {
            if let Some((pattern, cancelled)) = target.borrow().as_ref()
                && statement.sql().contains(pattern)
            {
                cancelled.store(true, Ordering::SeqCst);
            }
        }),
        _ => {}
    }
}

fn seed(store: &Sqlite) {
    store
        .connection
        .borrow()
        .execute_batch(
            "INSERT INTO topics(name,capacity) VALUES ('cpu',3),('`repo`',2),('disk',1);
         INSERT INTO tasks(id,name,state,autostart_default,stopped,metadata) VALUES
            (1,'`first`','queued',0,1,'{\"number\":1.234567890123456789e120}'),
            (2,'second','queued',1,0,'{}'),
            (3,'owner','running',1,0,'{}'),
            (4,'finished','completed',1,0,'{}'),
            (5,'unlinked','registered',1,0,'{}');
         INSERT INTO task_topics(task_id,topic_name) VALUES
            (1,'cpu'),(1,'`repo`'),(2,'cpu'),(3,'`repo`'),(4,'cpu'),(4,'`repo`');",
        )
        .unwrap();
}

#[test]
fn batch_reads_and_grouped_counts_honor_every_filter_and_restore_complete_tasks() {
    let (_directory, mut store) = fixture();
    seed(&store);
    let expected = store
        .transaction(|records| {
            ["`first`", "second", "owner", "finished", "unlinked"]
                .into_iter()
                .map(|name| Ok(records.tasks().task(name)?.unwrap()))
                .collect::<Result<Vec<_>>>()
        })
        .unwrap();

    for state in [
        TaskState::Registered,
        TaskState::Queued,
        TaskState::Running,
        TaskState::Completed,
    ] {
        for topic in [None, Some("cpu"), Some("`repo`"), Some("absent")] {
            for before_sequence in [None, Some(1), Some(3), Some(10)] {
                let filter = TaskFilter {
                    topic: topic.map(String::from),
                    state,
                    before_sequence,
                };
                let selected = expected
                    .iter()
                    .filter(|task| {
                        task.state() == state
                            && topic
                                .is_none_or(|name| task.topics().iter().any(|topic| topic == name))
                            && before_sequence.is_none_or(|sequence| task.sequence() < sequence)
                    })
                    .cloned()
                    .collect::<Vec<_>>();
                let mut expected_counts = BTreeMap::<String, u64>::new();
                for task in &selected {
                    for topic in task.topics() {
                        *expected_counts.entry(topic.clone()).or_default() += 1;
                    }
                }

                let (actual, counts, count) = store
                    .transaction(|records| {
                        Ok((
                            records.tasks().tasks(&filter)?,
                            records.tasks().counts_by_topic(&filter)?,
                            records.tasks().count_tasks(&filter)?,
                        ))
                    })
                    .unwrap();

                assert_eq!(actual, selected);
                assert_eq!(counts, expected_counts);
                assert_eq!(count, selected.len() as u64);
            }
        }
    }
}

#[test]
fn batch_loading_and_grouped_counts_observe_cancellation_during_row_reads() {
    for pattern in [
        "SELECT t.id,t.name",
        "SELECT t.id,m.topic_name",
        "SELECT m.topic_name,count(*)",
    ] {
        let (_directory, mut store) = fixture();
        seed(&store);
        CANCEL_ON_READ
            .with(|target| *target.borrow_mut() = Some((pattern.into(), store.cancelled.clone())));
        store
            .connection
            .borrow()
            .trace_v2(TraceEventCodes::SQLITE_TRACE_ROW, Some(trace));
        let filter = TaskFilter {
            topic: None,
            state: TaskState::Queued,
            before_sequence: None,
        };

        let result = store.transaction(|records| {
            if pattern.starts_with("SELECT m.") {
                records.tasks().counts_by_topic(&filter).map(|_| ())
            } else {
                records.tasks().tasks(&filter).map(|_| ())
            }
        });

        CANCEL_ON_READ.with(|target| *target.borrow_mut() = None);
        assert!(
            matches!(result, Err(Error::Interrupted)),
            "{pattern}: {result:?}"
        );
        store.cancelled.store(false, Ordering::SeqCst);
        assert_eq!(task(&store, "`first`").state(), TaskState::Queued);
    }
}

#[test]
fn blocked_admission_has_a_constant_select_budget_as_the_queue_grows() {
    for stopped in [false, true] {
        for queued in [1, 16, 128] {
            let (_directory, store) = fixture();
            let mut connection = store.connection.borrow_mut();
            let tx = connection.transaction().unwrap();
            tx.execute_batch(
                "INSERT INTO topics(name,capacity) VALUES ('cpu',1),('repo',1);
                 INSERT INTO tasks(id,name,state) VALUES (1,'owner','running');
                 INSERT INTO task_topics(task_id,topic_name) VALUES (1,'cpu'),(1,'repo');",
            )
            .unwrap();
            for index in 0..queued {
                let id = index + 2;
                tx.execute(
                    "INSERT INTO tasks(id,name,state,stopped) VALUES (?1,?2,'queued',?3)",
                    rusqlite::params![id, format!("job-{index}"), stopped],
                )
                .unwrap();
                tx.execute(
                    "INSERT INTO task_topics(task_id,topic_name) VALUES (?1,'cpu'),(?1,'repo')",
                    [id],
                )
                .unwrap();
            }
            tx.commit().unwrap();
            connection.trace_v2(TraceEventCodes::SQLITE_TRACE_STMT, Some(trace));
            drop(connection);
            SELECTS.set(0);

            SetTopicCapacityInteractor::new(store.clone())
                .set_capacity(Topic::new("cpu".into(), 1).unwrap())
                .unwrap();

            // Two capacity-validation reads plus four admission-snapshot reads.
            assert_eq!(SELECTS.get(), 6, "queued={queued}, stopped={stopped}");
            assert_eq!(usage(&store, "cpu"), 1);
            assert_eq!(task(&store, "job-0").state(), TaskState::Queued);
        }
    }
}

#[test]
fn batch_reads_reject_structurally_invalid_stored_tasks() {
    let (_directory, mut store) = fixture();
    seed(&store);
    store
        .connection
        .borrow()
        .execute("DELETE FROM task_topics WHERE task_id=1", [])
        .unwrap();

    let result = store.transaction(|records| {
        records.tasks().tasks(&TaskFilter {
            topic: None,
            state: TaskState::Queued,
            before_sequence: None,
        })
    });

    assert!(matches!(result, Err(Error::Storage(_))));
}
