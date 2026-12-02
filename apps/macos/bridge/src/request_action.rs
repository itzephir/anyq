use anyq_desktop_runtime::preference_input::PreferenceInput;
use serde::Deserialize;

#[derive(Deserialize)]
#[serde(tag = "action", rename_all = "snake_case", deny_unknown_fields)]
pub enum RequestAction {
    Refresh,
    GetState,
    SetVisible { visible: bool },
    SavePreferences { preferences: PreferenceInput },
    GetAutolaunch,
    SetAutolaunch { enabled: bool },
}
