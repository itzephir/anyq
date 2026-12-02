use crate::ports::{TaskFilter, UnitOfWork};
use crate::record_event::task_event;
use anyq_queue_api::QueueEventKind;
use anyq_queue_api::{Error, ResourceAvailability, Result, StartOutcome, Task, TaskState};
use std::collections::BTreeMap;

pub(crate) fn admit_queued_tasks(records: &mut dyn UnitOfWork) -> Result<()> {
    let mut queued = records.tasks().tasks(&TaskFilter {
        topic: None,
        state: TaskState::Queued,
        before_sequence: None,
    })?;
    if queued.is_empty() {
        return Ok(());
    }
    queued.sort_by_key(Task::sequence);

    let running = records.tasks().counts_by_topic(&TaskFilter {
        topic: None,
        state: TaskState::Running,
        before_sequence: None,
    })?;
    let mut availability = records
        .topics()
        .topics()?
        .into_iter()
        .map(|topic| {
            let resource = ResourceAvailability {
                running: running.get(&topic.name).copied().unwrap_or_default(),
                queued_before: 0,
                topic,
            };

            (resource.topic.name.clone(), resource)
        })
        .collect::<BTreeMap<_, _>>();

    for mut task in queued {
        let resources = task
            .topics()
            .iter()
            .map(|name| {
                availability
                    .get(name)
                    .cloned()
                    .ok_or_else(|| missing_topic(name))
            })
            .collect::<Result<Vec<_>>>()?;
        let topics = resources
            .iter()
            .map(|resource| resource.topic.clone())
            .collect::<Vec<_>>();

        let started =
            task.permits_autostart(&topics) && task.try_start(&resources)? == StartOutcome::Started;
        if started {
            records.tasks().save_task(&task)?;
            task_event(records, QueueEventKind::TaskRunning, &task)?;
        }

        // Earlier admissions occupy slots; every task left queued retains its position.
        for name in task.topics() {
            let resource = availability
                .get_mut(name)
                .ok_or_else(|| missing_topic(name))?;
            if started {
                resource.running += 1;
            } else {
                resource.queued_before += 1;
            }
        }
    }

    Ok(())
}

fn missing_topic(name: &str) -> Error {
    Error::Storage(format!("missing task topic '{name}'"))
}
