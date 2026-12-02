mod request;
mod request_action;
mod transport;

use anyq_desktop_api::PanelPreferences;
use anyq_desktop_runtime::controller::{Controller, DisplayClock};
use anyq_queue_api::{Error, ObserveQueueRequest};
use std::{
    path::Path,
    sync::{
        Arc,
        atomic::{AtomicBool, Ordering},
    },
};

fn main() {
    // Owners launched by the shared client never initialize a GUI or open a new queue.
    let arguments: Vec<_> = std::env::args_os().skip(1).collect();
    if arguments == ["daemon", "start"] {
        let result = start_default_owner();
        if let Err(error) = result {
            eprintln!("anyq launcher: {error}");
            std::process::exit(2);
        }
        return;
    }
    if arguments.len() == 4
        && arguments[0] == "daemon"
        && arguments[1] == "run"
        && arguments[2] == "--db"
    {
        let cancelled = Arc::new(AtomicBool::new(false));
        let signal = cancelled.clone();
        if ctrlc::set_handler(move || {
            signal.store(true, Ordering::SeqCst);
        })
        .is_err()
        {
            std::process::exit(2);
        }
        let directory = match anyq_config_impl::paths::home() {
            Ok(home) => home.join(".anyq/plugins"),
            Err(_) => std::process::exit(2),
        };
        if anyq_daemon_impl::run(Path::new(&arguments[3]), &directory, cancelled).is_err() {
            std::process::exit(2);
        }
        return;
    }

    let result = run();
    if let Err(error) = result {
        eprintln!("anyq panel: {error}");
        std::process::exit(2);
    }
}

fn start_default_owner() -> Result<(), Box<dyn std::error::Error>> {
    let home = anyq_config_impl::paths::home()?;
    let cancelled = Arc::new(AtomicBool::new(false));
    let config = anyq_config_impl::open(&home.join(".anyq/config.toml"), cancelled.clone())
        .get_config
        .get()?;
    let selection = anyq_config_impl::paths::resolve_database(None, config.db_path())?;
    let policy = anyq_queue_api::QueuePolicy {
        autocreate: anyq_queue_api::AutoCreatePolicy {
            tasks: config.task_autocreate(),
            topics: config.topic_autocreate(),
        },
        task_autostart: config.task_autostart(),
    };
    anyq_daemon_impl::daemon_start(&selection.path, policy, cancelled)?;

    Ok(())
}

fn run() -> Result<(), Box<dyn std::error::Error>> {
    let home = anyq_config_impl::paths::home()?;
    let config_path = home.join(".anyq/config.toml");
    let preference_path = home.join(".anyq/panel.toml");
    let owner_executable = anyq_autolaunch_impl::retain_launcher(&home)?;
    let configuration_directory = std::env::var_os("XDG_CONFIG_HOME").map(std::path::PathBuf::from);
    let autolaunch = anyq_autolaunch_impl::open(
        &home,
        configuration_directory.as_deref(),
        &std::env::current_exe()?,
        Arc::new(AtomicBool::new(false)),
    )?;
    let resolve = Arc::new(move |preferences: &PanelPreferences| {
        let config = anyq_config_impl::open(&config_path, Arc::new(AtomicBool::new(false)))
            .get_config
            .get()
            .map_err(|error| Error::Storage(error.to_string()))?;
        let mut selection = anyq_config_impl::paths::resolve_database(
            preferences.database_override.as_deref().map(Path::new),
            config.db_path(),
        )
        .map_err(|error| Error::Storage(error.to_string()))?;
        let absolute = std::path::absolute(&selection.path)
            .map_err(|error| Error::Storage(error.to_string()))?;
        selection.path = anyq_daemon_impl::canonical_database_path(&absolute).unwrap_or(absolute);
        Ok(selection)
    });
    let default_database = resolve(&PanelPreferences::default())
        .ok()
        .map(|selection| selection.path);
    let startup_executable = owner_executable.clone();
    let default_resolve = resolve.clone();
    let observe = Arc::new(move |path: &Path, cancelled: Arc<AtomicBool>| {
        let startup = match default_resolve(&PanelPreferences::default()) {
            Ok(selection)
                if anyq_daemon_impl::same_database(&selection.path, path).unwrap_or(false) =>
            {
                anyq_daemon_impl::OwnerStartup::Automatic
            }
            _ => anyq_daemon_impl::OwnerStartup::ExistingOnly,
        };
        let mut observer =
            anyq_daemon_impl::observe_with_owner(path, cancelled, &owner_executable, startup)?;
        observer.observe(ObserveQueueRequest::default())
    });
    let clock: Arc<DisplayClock> = Arc::new(|| {
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map(|value| value.as_millis() as u64)
            .unwrap_or_default()
    });
    #[cfg(feature = "integration-test-hooks")]
    let clock: Arc<DisplayClock> = match std::env::var("ANYQ_PANEL_TEST_CLOCK") {
        Ok(timestamp) => {
            let timestamp = timestamp.parse::<u64>()?;
            Arc::new(move || timestamp)
        }
        Err(_) => clock,
    };
    let controller = Arc::new(Controller::new(
        anyq_desktop_impl::get_preferences(&preference_path).get(),
        anyq_desktop_impl::set_preferences(&preference_path),
        resolve,
        observe,
        clock,
    ));
    if let Some(directory) = std::env::current_exe()?.parent().and_then(Path::parent) {
        for name in ["shell", "timeout"] {
            let source = directory.join("Resources/plugins").join(name);
            if source.is_file() {
                anyq_plugin_impl::install_missing_binary(
                    &source,
                    &home.join(".anyq/plugins").join(name),
                    &AtomicBool::new(false),
                )?;
            }
        }
    }
    if let Some(path) = default_database {
        let _ = anyq_daemon_impl::ensure_owner(
            &path,
            Arc::new(AtomicBool::new(false)),
            Some(&startup_executable),
        );
    }
    transport::serve(controller, autolaunch)?;

    Ok(())
}
