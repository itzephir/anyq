use super::TaskFilter;
use anyq_queue_api::{Result, Task};
use std::collections::BTreeMap;

pub trait TaskRecords {
    fn task_names(&mut self) -> Result<Vec<String>>;

    fn tasks(&mut self, filter: &TaskFilter) -> Result<Vec<Task>>;

    fn task(&mut self, name: &str) -> Result<Option<Task>>;

    fn insert_task(&mut self, name: &str) -> Result<Task>;

    fn save_task(&mut self, task: &Task) -> Result<()>;

    fn count_tasks(&mut self, filter: &TaskFilter) -> Result<u64>;

    /// Count all memberships of matching tasks, grouped by attached topic.
    fn counts_by_topic(&mut self, filter: &TaskFilter) -> Result<BTreeMap<String, u64>>;
}
