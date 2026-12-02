use crate::restore_metadata::restore_metadata;
use anyq_queue_api::{Error, Result, Task, TaskState};
use rusqlite::Row;

pub(crate) struct StoredTask {
    pub sequence: i64,
    name: String,
    state: String,
    autostart_default: bool,
    stopped: bool,
    metadata: String,
}

impl StoredTask {
    pub fn read(row: &Row<'_>) -> rusqlite::Result<Self> {
        Ok(Self {
            sequence: row.get(0)?,
            name: row.get(1)?,
            state: row.get(2)?,
            autostart_default: row.get(3)?,
            stopped: row.get(4)?,
            metadata: row.get(5)?,
        })
    }

    pub fn restore(self, topics: Vec<String>) -> Result<Task> {
        let state = match self.state.as_str() {
            "registered" => TaskState::Registered,
            "queued" => TaskState::Queued,
            "running" => TaskState::Running,
            "completed" => TaskState::Completed,
            value => return Err(Error::Storage(format!("unknown task state '{value}'"))),
        };
        let metadata = restore_metadata(&self.metadata)?;

        Task::restore_with_metadata(self.sequence, self.name, state, topics, metadata)
            .map(|task| task.with_start_policy(self.autostart_default, self.stopped))
            .map_err(|error| Error::Storage(error.to_string()))
    }
}
