use super::memory::Memory;
use crate::admit_queued_tasks::admit_queued_tasks;
use crate::ports::{TaskFilter, UnitOfWork};
use anyq_queue_api::{QueueEventKind, Result, StartOutcome, Task, TaskState, Topic};

fn reference_admission(records: &mut dyn UnitOfWork) -> Result<()> {
    let mut queued = records.tasks().tasks(&TaskFilter {
        topic: None,
        state: TaskState::Queued,
        before_sequence: None,
    })?;
    queued.sort_by_key(Task::sequence);

    for mut task in queued {
        let resources = crate::resource_availability::resource_availability(records, &task)?;
        let topics = resources
            .iter()
            .map(|item| item.topic.clone())
            .collect::<Vec<_>>();
        if task.permits_autostart(&topics) && task.try_start(&resources)? == StartOutcome::Started {
            records.tasks().save_task(&task)?;
            crate::record_event::task_event(records, QueueEventKind::TaskRunning, &task)?;
        }
    }

    Ok(())
}

fn next(seed: &mut u64) -> u64 {
    *seed = seed.wrapping_mul(6364136223846793005).wrapping_add(1);

    *seed >> 32
}

fn fixture(mut seed: u64) -> Memory {
    let mut memory = Memory::default();

    for name in ["cpu", "gpu", "`disk`"] {
        let mut topic = Topic::restore(name.into(), (next(&mut seed) % 3 + 1) as u32).unwrap();
        topic.autostart = match next(&mut seed) % 3 {
            0 => None,
            1 => Some(false),
            _ => Some(true),
        };
        for _ in 0..next(&mut seed) % u64::from(topic.capacity + 1) {
            let sequence = memory.tasks.len() as i64 + 1;
            memory.tasks.push(
                Task::restore(
                    sequence,
                    format!("owner-{sequence}"),
                    TaskState::Running,
                    vec![name.into()],
                )
                .unwrap(),
            );
        }
        memory.topics.push(topic);
    }

    for _ in 0..12 {
        let mask = next(&mut seed) % 7 + 1;
        let topics = memory
            .topics
            .iter()
            .enumerate()
            .filter(|(index, _)| mask & (1 << index) != 0)
            .map(|(_, topic)| topic.name.clone())
            .collect();
        let sequence = memory.tasks.len() as i64 + 1;
        memory.tasks.push(
            Task::restore(
                sequence,
                format!("job-{sequence}"),
                TaskState::Queued,
                topics,
            )
            .unwrap()
            .with_start_policy(next(&mut seed) % 2 == 0, next(&mut seed) % 4 == 0),
        );
    }
    // Storage order must not become admission order.
    memory.tasks.reverse();

    memory
}

#[test]
fn snapshot_matches_previous_admission_and_events_across_generated_queues() {
    for seed in 0..1024 {
        let mut expected = fixture(seed);
        let mut actual = expected.clone();

        reference_admission(&mut expected).unwrap();
        admit_queued_tasks(&mut actual).unwrap();

        assert_eq!(actual, expected, "queue seed {seed}");
    }
}

#[test]
fn snapshot_rejects_missing_topics_without_admitting_the_task() {
    let mut memory = Memory {
        tasks: vec![
            Task::restore(1, "job".into(), TaskState::Queued, vec!["missing".into()]).unwrap(),
        ],
        ..Memory::default()
    };
    let before = memory.clone();

    let result = admit_queued_tasks(&mut memory);

    assert!(
        result
            .unwrap_err()
            .to_string()
            .contains("missing task topic")
    );
    assert_eq!(memory, before);
}
