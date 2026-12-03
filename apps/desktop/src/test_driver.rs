//! Private, feature-gated native UI test transport; absent from shipping builds.
use crate::{commands, controller::Controller};
use serde_json::{Value, json};
use std::{
    fs,
    path::{Path, PathBuf},
    sync::Arc,
    time::{Duration, Instant},
};
use tauri::{Emitter, Manager};

pub struct TestDriver {
    directory: PathBuf,
}

pub fn isolate_renderer(mut context: tauri::Context) -> tauri::Context {
    if std::env::var_os("ANYQ_PANEL_TEST_DIR").is_some() {
        for window in &mut context.config_mut().app.windows {
            // GTK protocol registration is shared by the data-directory context;
            // isolate its ordinary profile through the test's private XDG paths.
            window.incognito = !cfg!(target_os = "linux");
        }
    }

    context
}

fn write_response(driver: &TestDriver, id: u64, value: Value) -> Result<(), String> {
    let temporary = driver.directory.join(format!("response-{id}.tmp"));
    let target = driver.directory.join(format!("response-{id}.json"));
    fs::write(
        &temporary,
        serde_json::to_vec(&value).map_err(|error| error.to_string())?,
    )
    .map_err(|error| error.to_string())?;
    fs::rename(temporary, target).map_err(|error| error.to_string())
}

fn request_resize(
    window: &tauri::WebviewWindow,
    driver: &TestDriver,
    command: &Value,
) -> Result<(), String> {
    if command["preserve_size"].as_bool().unwrap_or(false) {
        return Ok(());
    }

    let size = tauri::LogicalSize::new(
        command["width"].as_f64().unwrap_or(1000.0),
        command["height"].as_f64().unwrap_or(700.0),
    );
    let Some(name) = command["resize_gate"].as_str() else {
        return window.set_size(size).map_err(|error| error.to_string());
    };
    if Path::new(name).file_name() != Some(std::ffi::OsStr::new(name)) {
        return Err("resize gate must name a file in the private driver directory".into());
    }

    let gate = driver.directory.join(name);
    let window = window.clone();
    std::thread::spawn(move || {
        let deadline = Instant::now() + Duration::from_secs(20);
        while !gate.is_file() {
            if Instant::now() >= deadline {
                eprintln!("Native resize gate did not open: {}", gate.display());
                return;
            }
            std::thread::sleep(Duration::from_millis(20));
        }
        if let Err(error) = window.set_size(size) {
            eprintln!("Deferred native resize failed: {error}");
        }
    });

    Ok(())
}

#[tauri::command]
pub fn test_report(
    window: tauri::WebviewWindow,
    driver: tauri::State<'_, TestDriver>,
    id: u64,
    payload: Value,
) -> Result<(), String> {
    let position = window.inner_position().ok();
    let size = window.inner_size().map_err(|error| error.to_string())?;
    let scale = window.scale_factor().map_err(|error| error.to_string())?;
    let tray = window
        .app_handle()
        .try_state::<crate::shell::Shell>()
        .is_some_and(|shell| shell.usable.load(std::sync::atomic::Ordering::SeqCst));

    let outer_position = window.outer_position().ok();
    let outer_size = window.outer_size().map_err(|error| error.to_string())?;
    let work_area = window
        .current_monitor()
        .map_err(|error| error.to_string())?
        .map(|monitor| {
            let bounds = monitor.work_area();
            json!({"x":bounds.position.x,"y":bounds.position.y,"width":bounds.size.width,"height":bounds.size.height})
        });
    #[cfg(windows)]
    let native_handle = window.hwnd().ok().map(|value| value.0 as usize);
    #[cfg(not(windows))]
    let native_handle: Option<usize> = None;
    write_response(
        &driver,
        id,
        json!({ "payload": payload, "rect": {"x":position.map(|point|point.x),"y":position.map(|point|point.y),"width":size.width,"height":size.height,"scale":scale}, "tray":tray, "native_handle":native_handle, "work_area":work_area, "outer": {"x":outer_position.map(|point|point.x),"y":outer_position.map(|point|point.y),"width":outer_size.width,"height":outer_size.height} }),
    )
}

pub fn install(app: &tauri::AppHandle) -> Result<(), Box<dyn std::error::Error>> {
    let Some(directory) = std::env::var_os("ANYQ_PANEL_TEST_DIR").map(PathBuf::from) else {
        return Ok(());
    };
    if !directory.is_absolute() || !directory.is_dir() {
        return Err("test driver requires an existing absolute private directory".into());
    }
    app.manage(TestDriver { directory });
    let app = app.clone();
    std::thread::spawn(move || {
        let mut seen = 0;
        while !app.state::<Arc<Controller>>().session().stopped {
            let driver = app.state::<TestDriver>();
            // Each request has its own immutable file: Windows can keep a reader
            // open without blocking publication of the next request.
            let command = fs::read(driver.directory.join(format!("command-{}.json", seen + 1)))
                .ok()
                .filter(|bytes| bytes.len() <= 65_536)
                .and_then(|bytes| serde_json::from_slice::<Value>(&bytes).ok());
            if let Some(command) = command {
                if let Some(id) = command["id"].as_u64().filter(|id| *id > seen) {
                    seen = id;
                    let label = command["window"].as_str().unwrap_or("main");
                    if command["native"] == "shell-state" {
                        let payload = match crate::test_shell_state::snapshot(&app) {
                            Ok(value) => json!({"ok":true,"value":value}),
                            Err(error) => json!({"ok":false,"error":error.to_string()}),
                        };
                        let _ = write_response(&driver, id, json!({"payload":payload}));
                        continue;
                    }
                    if let Some(window) = app.get_webview_window(label) {
                        let result = match command["native"].as_str() {
                            Some("publish-state") => app
                                .emit_to(label, "panel-state", command["payload"].clone())
                                .map_err(|error| error.to_string()),
                            Some("open-main") => commands::show_main(app.clone(), None, false),
                            Some("compact") => window
                                .show()
                                .and_then(|()| window.set_focus())
                                .map_err(|error| error.to_string()),
                            Some("position") => {
                                let x = command["x"].as_f64().unwrap_or(0.0);
                                let y = command["y"].as_f64().unwrap_or(0.0);
                                let result = if cfg!(target_os = "macos") {
                                    window.set_position(tauri::LogicalPosition::new(x, y))
                                } else {
                                    window.set_position(tauri::PhysicalPosition::new(x, y))
                                };
                                result.map_err(|error| error.to_string())
                            }
                            Some("cursor") => window
                                .inner_position()
                                .and_then(|position| {
                                    window.set_cursor_position(tauri::PhysicalPosition::new(
                                        command["x"].as_f64().unwrap_or(0.0)
                                            - f64::from(position.x),
                                        command["y"].as_f64().unwrap_or(0.0)
                                            - f64::from(position.y),
                                    ))
                                })
                                .map_err(|error| error.to_string()),
                            Some("resize") => window
                                .show()
                                .and_then(|()| window.set_focus())
                                .and_then(|()| {
                                    command["decorations"]
                                        .as_bool()
                                        .map_or(Ok(()), |enabled| window.set_decorations(enabled))
                                })
                                .map_err(|error| error.to_string())
                                .and_then(|()| {
                                    if window.outer_position().is_ok() {
                                        window
                                            .set_position(tauri::LogicalPosition::new(10.0, 30.0))
                                            .map_err(|error| error.to_string())?;
                                    }
                                    request_resize(&window, &driver, &command)
                                }),
                            Some("quit" | "close-main") => {
                                let _ = write_response(
                                    &driver,
                                    id,
                                    json!({"payload":{"ok":true,"value":null}}),
                                );
                                if command["native"] == "quit" {
                                    app.exit(0);
                                } else {
                                    let _ = window.close();
                                }
                                continue;
                            }
                            _ => Ok(()),
                        };
                        if let Err(error) = result {
                            let _ = write_response(
                                &driver,
                                id,
                                json!({"payload":{"ok":false,"error":error}}),
                            );
                            continue;
                        }
                        if command["native"] == "position" {
                            let _ = write_response(
                                &driver,
                                id,
                                json!({"payload":{"ok":true,"value":null}}),
                            );
                            continue;
                        }
                        let script = command["script"].as_str().unwrap_or("return null;");
                        let script = format!(
                            r#"(async()=>{{try{{await document.fonts.ready;const value=await(async()=>{{{script}}})();await new Promise(r=>{{setTimeout(r,150);requestAnimationFrame(()=>requestAnimationFrame(r));}});await window.__TAURI__.core.invoke('test_report',{{id:{id},payload:{{ok:true,value,viewport:[innerWidth,innerHeight]}}}});}}catch(error){{await window.__TAURI__.core.invoke('test_report',{{id:{id},payload:{{ok:false,error:String(error)}}}});}}}})()"#
                        );
                        if let Err(error) = window.eval(&script) {
                            let _ = write_response(
                                &driver,
                                id,
                                json!({"payload":{"ok":false,"error":error.to_string()}}),
                            );
                        }
                    }
                }
            }
            std::thread::sleep(Duration::from_millis(20));
        }
    });

    Ok(())
}

pub fn fixed_clock() -> Result<Option<u64>, std::num::ParseIntError> {
    std::env::var("ANYQ_PANEL_TEST_CLOCK")
        .ok()
        .map(|value| value.parse())
        .transpose()
}

pub fn clock_plugin() -> tauri::plugin::TauriPlugin<tauri::Wry> {
    let script = if std::env::var_os("ANYQ_PANEL_TEST_CLOCK").is_some() {
        "(()=>{const original=Date.prototype.toLocaleTimeString;Date.prototype.toLocaleTimeString=function(locales,options){return original.call(this,locales,{...options,timeZone:'UTC'});};})()"
    } else {
        ""
    };
    tauri::plugin::Builder::new("desktop-test-clock")
        .js_init_script(script.to_owned())
        .build()
}
