use crate::{HostFrame, MAX_FRAME_BYTES, encode, host_chunk::HostChunk};
use anyq_queue_api::{Error, Result};

/// Encode one logical host message as consecutive bounded JSON lines, without
/// a final newline. Physical lines inside a chunk sequence must not interleave.
pub fn encode_host(frame: &HostFrame) -> Result<Vec<u8>> {
    let payload = serde_json::to_string(frame)
        .map_err(|_| Error::Invalid("cannot encode plugin frame".into()))?;
    if payload.len() <= MAX_FRAME_BYTES {
        return Ok(payload.into_bytes());
    }

    let mut output = Vec::new();
    let mut offset = 0;
    while offset < payload.len() {
        // Escaping a serialized JSON segment can double its size. Leave room
        // for that expansion and the chunk envelope within the physical limit.
        let mut end = (offset + MAX_FRAME_BYTES / 4).min(payload.len());
        while !payload.is_char_boundary(end) {
            end -= 1;
        }
        let chunk = encode(&HostChunk::Chunk {
            offset,
            total: payload.len(),
            data: payload[offset..end].into(),
        })?;
        if !output.is_empty() {
            output.push(b'\n');
        }
        output.extend_from_slice(&chunk);
        offset = end;
    }

    Ok(output)
}
