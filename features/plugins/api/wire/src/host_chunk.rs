use serde::{Deserialize, Serialize};

#[derive(Debug, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "kebab-case", deny_unknown_fields)]
pub(crate) enum HostChunk {
    Chunk {
        offset: usize,
        total: usize,
        data: String,
    },
}
