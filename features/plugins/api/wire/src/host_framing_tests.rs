use crate::{CapabilityResult, HostDecoder, HostFrame, MAX_FRAME_BYTES, encode, encode_host};

fn chunk(offset: usize, total: usize, data: &str) -> Vec<u8> {
    serde_json::to_vec(&serde_json::json!({
        "type": "chunk", "offset": offset, "total": total, "data": data,
    }))
    .unwrap()
}

#[test]
fn large_unicode_and_escaped_host_message_round_trips_through_bounded_lines() {
    let frame = HostFrame::Result {
        id: "response".into(),
        result: CapabilityResult::Error {
            category: "fixture".into(),
            message: "界\"\\\n".repeat(MAX_FRAME_BYTES / 5),
        },
    };
    let expected = serde_json::to_vec(&frame).unwrap();
    assert!(encode(&frame).is_err());
    let bytes = encode_host(&frame).unwrap();
    let lines = bytes.split(|byte| *byte == b'\n').collect::<Vec<_>>();
    let mut decoder = HostDecoder::default();

    for (index, line) in lines.iter().enumerate() {
        assert!(line.len() <= MAX_FRAME_BYTES);
        let decoded = decoder.push(line).unwrap();
        if index == lines.len() - 1 {
            assert_eq!(serde_json::to_vec(&decoded.unwrap()).unwrap(), expected);
        } else {
            assert!(decoded.is_none());
            assert!(decoder.finish().is_err());
        }
    }

    assert!(lines.len() > 1);
    decoder.finish().unwrap();
    assert!(matches!(
        decoder
            .push(&encode_host(&HostFrame::Stop).unwrap())
            .unwrap(),
        Some(HostFrame::Stop)
    ));
}

#[test]
fn small_host_messages_keep_their_existing_representation() {
    let frame = HostFrame::Stop;
    let mut decoder = HostDecoder::default();

    assert_eq!(encode_host(&frame).unwrap(), encode(&frame).unwrap());
    assert!(matches!(
        decoder.push(&encode_host(&frame).unwrap()).unwrap(),
        Some(HostFrame::Stop)
    ));
    decoder.finish().unwrap();
}

#[test]
fn malformed_and_interrupted_chunks_never_form_a_delivery() {
    let total = MAX_FRAME_BYTES + 1;
    for invalid in [
        chunk(1, total, "x"),
        chunk(0, 1, "x"),
        chunk(0, total, ""),
        chunk(usize::MAX, total, "x"),
        vec![b'x'; MAX_FRAME_BYTES + 1],
    ] {
        assert!(HostDecoder::default().push(&invalid).is_err());
    }
    for invalid in [
        chunk(0, total, "y"),
        chunk(2, total, "y"),
        chunk(1, total + 1, "y"),
        encode(&HostFrame::Stop).unwrap(),
    ] {
        let mut decoder = HostDecoder::default();
        assert!(decoder.push(&chunk(0, total, "x")).unwrap().is_none());

        assert!(decoder.push(&invalid).is_err());
        assert!(decoder.finish().is_err());
    }
}

#[test]
fn chunk_length_cannot_overrun_the_announced_total() {
    let total = MAX_FRAME_BYTES + 1;
    let mut decoder = HostDecoder::default();
    let half = "x".repeat(MAX_FRAME_BYTES / 2);
    assert!(decoder.push(&chunk(0, total, &half)).unwrap().is_none());
    assert!(
        decoder
            .push(&chunk(half.len(), total, &half))
            .unwrap()
            .is_none()
    );

    assert!(decoder.push(&chunk(MAX_FRAME_BYTES, total, "xx")).is_err());
}

#[test]
fn complete_chunks_cannot_contain_another_chunk_envelope() {
    let total = MAX_FRAME_BYTES + 1;
    let nested = format!("{{\"type\":\"chunk\",\"data\":\"{}\"}}", "x".repeat(total));
    let mut decoder = HostDecoder::default();
    let mut result = Ok(None);

    for (index, data) in nested.as_bytes().chunks(MAX_FRAME_BYTES / 4).enumerate() {
        result = decoder.push(&chunk(
            index * (MAX_FRAME_BYTES / 4),
            nested.len(),
            std::str::from_utf8(data).unwrap(),
        ));
    }

    assert!(result.is_err());
}
