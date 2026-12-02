use crate::{request::Request, request_action::RequestAction};
use anyq_autolaunch_api::{AutolaunchServices, SetAutolaunchRequest};
use anyq_desktop_runtime::{controller::Controller, presentation};
use serde_json::{Value, json};
use std::{
    io::{self, BufRead, Read, Write},
    sync::{Arc, Mutex},
};

const INPUT_LIMIT: u64 = 65_536;

fn publish(output: &Mutex<io::Stdout>, value: Value) -> io::Result<()> {
    let mut output = output
        .lock()
        .map_err(|_| io::Error::other("output lock poisoned"))?;
    serde_json::to_writer(&mut *output, &value)?;
    output.write_all(b"\n")?;
    output.flush()
}

pub fn serve(controller: Arc<Controller>, mut autolaunch: AutolaunchServices) -> io::Result<()> {
    let output = Arc::new(Mutex::new(io::stdout()));
    let publisher = output.clone();
    let worker_controller = controller.clone();
    let worker = std::thread::spawn(move || {
        worker_controller.run(|| {
            if publish(
                &publisher,
                json!({"event": "state", "value": presentation::state(&worker_controller)}),
            )
            .is_err()
            {
                worker_controller.stop();
            }
        });
    });
    let result = read_requests(&controller, &mut autolaunch, &output);
    controller.stop();
    worker
        .join()
        .map_err(|_| io::Error::other("observation worker panicked"))?;

    result
}

fn read_requests(
    controller: &Controller,
    autolaunch: &mut AutolaunchServices,
    output: &Mutex<io::Stdout>,
) -> io::Result<()> {
    let mut input = io::stdin().lock();
    loop {
        let mut bytes = Vec::new();
        let count = input
            .by_ref()
            .take(INPUT_LIMIT + 1)
            .read_until(b'\n', &mut bytes)?;
        if count == 0 {
            return Ok(());
        }
        if count as u64 > INPUT_LIMIT || bytes.last() != Some(&b'\n') {
            return Err(io::Error::new(
                io::ErrorKind::InvalidData,
                "invalid panel request framing",
            ));
        }
        let request: Request = match serde_json::from_slice(&bytes) {
            Ok(request) => request,
            Err(error) => {
                publish(
                    output,
                    json!({"event": "protocol_error", "error": error.to_string()}),
                )?;
                continue;
            }
        };
        let result = route(controller, autolaunch, request.request);
        let response = match result {
            Ok(value) => json!({"id": request.id, "value": value}),
            Err(error) => json!({"id": request.id, "error": error}),
        };
        publish(output, response)?;
    }
}

fn route(
    controller: &Controller,
    autolaunch: &mut AutolaunchServices,
    request: RequestAction,
) -> Result<Value, String> {
    match request {
        RequestAction::Refresh => {
            controller.refresh();
            Ok(Value::Null)
        }
        RequestAction::GetState => Ok(presentation::state(controller)),
        RequestAction::SetVisible { visible } => {
            controller.set_visible(visible);
            Ok(Value::Null)
        }
        RequestAction::SavePreferences { preferences } => {
            controller
                .save(preferences.parse()?)
                .map_err(|error| error.to_string())?;
            Ok(presentation::state(controller))
        }
        RequestAction::GetAutolaunch => autolaunch
            .get
            .get()
            .map(Value::Bool)
            .map_err(|error| error.to_string()),
        RequestAction::SetAutolaunch { enabled } => autolaunch
            .set
            .set(SetAutolaunchRequest { enabled })
            .map(Value::Bool)
            .map_err(|error| error.to_string()),
    }
}
