use crate::{HostFrame, MAX_FRAME_BYTES, codec::decode_json, decode, host_chunk::HostChunk};
use anyq_queue_api::{Error, Result};

/// Reassemble host messages from bounded physical lines without performing IO.
#[derive(Default)]
pub struct HostDecoder {
    payload: Vec<u8>,
    total: Option<usize>,
}

impl HostDecoder {
    pub fn push(&mut self, line: &[u8]) -> Result<Option<HostFrame>> {
        if self.total.is_none()
            && let Ok(frame) = decode::<HostFrame>(line)
        {
            return Ok(Some(frame));
        }

        let HostChunk::Chunk {
            offset,
            total,
            data,
        } = decode(line)?;
        if total <= MAX_FRAME_BYTES
            || self.total.is_some_and(|expected| expected != total)
            || offset != self.payload.len()
            || data.is_empty()
            || data.len() > total.saturating_sub(offset)
        {
            return Err(Error::Invalid("invalid plugin host chunk sequence".into()));
        }

        self.total = Some(total);
        self.payload.extend_from_slice(data.as_bytes());
        if self.payload.len() == total {
            let frame = decode_json(&self.payload)?;
            self.payload.clear();
            self.total = None;

            return Ok(Some(frame));
        }

        Ok(None)
    }

    pub fn finish(&self) -> Result<()> {
        if self.total.is_some() {
            return Err(Error::Invalid("truncated plugin host message".into()));
        }

        Ok(())
    }
}
