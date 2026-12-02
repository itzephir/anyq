use crate::checkpoint::checkpoint;
use crate::storage_error::storage;
use crate::stored_task::StoredTask;
use anyq_queue_api::{Error, Result, Task, TaskState};
use anyq_queue_dispatch::ports::{TaskFilter, TaskRecords};
use anyq_queue_metadata::to_json;
use rusqlite::{Connection, OptionalExtension, params};
use std::{collections::BTreeMap, sync::atomic::AtomicBool};

const MATCHING_TASKS: &str = "WHERE (?1 IS NULL OR EXISTS (SELECT 1 FROM task_topics selected
        WHERE selected.task_id=t.id AND selected.topic_name=?1))
    AND t.state=?2 AND (?3 IS NULL OR t.id<?3)";

pub(crate) struct SqliteTasks<'a> {
    pub connection: &'a Connection,
    pub cancelled: &'a AtomicBool,
}

impl TaskRecords for SqliteTasks<'_> {
    fn tasks(&mut self, filter: &TaskFilter) -> Result<Vec<Task>> {
        let query = format!(
            "SELECT t.id,t.name,t.state,t.autostart_default,t.stopped,t.metadata
             FROM tasks t {MATCHING_TASKS} ORDER BY t.id"
        );
        let mut statement = self.connection.prepare(&query).map_err(storage)?;
        let rows = statement
            .query_map(
                params![filter.topic, filter.state.as_str(), filter.before_sequence],
                StoredTask::read,
            )
            .map_err(storage)?;
        let mut tasks = Vec::new();

        for row in rows {
            checkpoint("sqlite.read-task", self.cancelled)?;
            tasks.push(row.map_err(storage)?);
        }
        if tasks.is_empty() {
            return Ok(Vec::new());
        }

        let query = format!(
            "SELECT t.id,m.topic_name FROM tasks t JOIN task_topics m ON m.task_id=t.id
             {MATCHING_TASKS} ORDER BY t.id,m.topic_name"
        );
        let mut statement = self.connection.prepare(&query).map_err(storage)?;
        let rows = statement
            .query_map(
                params![filter.topic, filter.state.as_str(), filter.before_sequence],
                |row| Ok((row.get::<_, i64>(0)?, row.get::<_, String>(1)?)),
            )
            .map_err(storage)?;
        let mut memberships: BTreeMap<i64, Vec<String>> = BTreeMap::new();

        for row in rows {
            checkpoint("sqlite.read-membership", self.cancelled)?;
            let (sequence, topic) = row.map_err(storage)?;
            memberships.entry(sequence).or_default().push(topic);
        }

        tasks
            .into_iter()
            .map(|task| {
                checkpoint("sqlite.restore-task", self.cancelled)?;
                let topics = memberships.remove(&task.sequence).unwrap_or_default();

                task.restore(topics)
            })
            .collect()
    }

    fn counts_by_topic(&mut self, filter: &TaskFilter) -> Result<BTreeMap<String, u64>> {
        let query = format!(
            "SELECT m.topic_name,count(*) FROM tasks t JOIN task_topics m ON m.task_id=t.id
             {MATCHING_TASKS} GROUP BY m.topic_name"
        );
        let mut statement = self.connection.prepare(&query).map_err(storage)?;
        let rows = statement
            .query_map(
                params![filter.topic, filter.state.as_str(), filter.before_sequence],
                |row| Ok((row.get::<_, String>(0)?, row.get::<_, i64>(1)?)),
            )
            .map_err(storage)?;
        let mut counts = BTreeMap::new();

        for row in rows {
            checkpoint("sqlite.count-tasks-by-topic", self.cancelled)?;
            let (topic, count) = row.map_err(storage)?;
            counts.insert(topic, count as u64);
        }

        Ok(counts)
    }

    fn task_names(&mut self) -> Result<Vec<String>> {
        self.connection
            .prepare("SELECT name FROM tasks ORDER BY name")
            .map_err(storage)?
            .query_map([], |row| row.get(0))
            .map_err(storage)?
            .collect::<rusqlite::Result<_>>()
            .map_err(storage)
    }

    fn task(&mut self, name: &str) -> Result<Option<Task>> {
        let row = self
            .connection
            .query_row(
                "SELECT id,name,state,autostart_default,stopped,metadata FROM tasks WHERE name=?1",
                [name],
                StoredTask::read,
            )
            .optional()
            .map_err(storage)?;

        let Some(task) = row else {
            return Ok(None);
        };

        let mut statement = self
            .connection
            .prepare("SELECT topic_name FROM task_topics WHERE task_id=?1 ORDER BY topic_name")
            .map_err(storage)?;
        let topics = statement
            .query_map([task.sequence], |row| row.get::<_, String>(0))
            .map_err(storage)?
            .collect::<rusqlite::Result<_>>()
            .map_err(storage)?;

        task.restore(topics).map(Some)
    }

    fn insert_task(&mut self, name: &str) -> Result<Task> {
        self.connection
            .execute(
                "INSERT INTO tasks(name,state) VALUES (?1,'registered')",
                [name],
            )
            .map_err(storage)?;

        checkpoint("sqlite.after-task-insert", self.cancelled)?;

        Task::restore(
            self.connection.last_insert_rowid(),
            name.into(),
            TaskState::Registered,
            Vec::new(),
        )
    }

    fn save_task(&mut self, task: &Task) -> Result<()> {
        let changed = self
            .connection
            .execute(
                "UPDATE tasks SET state=?1,autostart_default=?4,stopped=?5,metadata=?6 WHERE id=?2 AND name=?3",
                params![
                    task.state().as_str(),
                    task.sequence(),
                    task.name(),
                    task.autostart_default(),
                    task.stopped(),
                    to_json(task.metadata().value())?
                ],
            )
            .map_err(storage)?;

        if changed != 1 {
            return Err(Error::Storage("cannot save a missing task".into()));
        }

        checkpoint("sqlite.after-task-update", self.cancelled)?;

        self.connection
            .execute(
                "DELETE FROM task_topics WHERE task_id=?1",
                [task.sequence()],
            )
            .map_err(storage)?;

        for topic in task.topics() {
            self.connection
                .execute(
                    "INSERT INTO task_topics(task_id,topic_name) VALUES (?1,?2)",
                    params![task.sequence(), topic],
                )
                .map_err(storage)?;
            checkpoint("sqlite.after-membership-write", self.cancelled)?;
        }

        Ok(())
    }

    fn count_tasks(&mut self, filter: &TaskFilter) -> Result<u64> {
        self.connection
            .query_row(
                &format!("SELECT count(*) FROM tasks t {MATCHING_TASKS}"),
                params![filter.topic, filter.state.as_str(), filter.before_sequence],
                |row| row.get::<_, i64>(0),
            )
            .map(|count| count as u64)
            .map_err(storage)
    }
}
