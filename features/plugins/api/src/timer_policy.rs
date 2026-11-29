use crate::PluginTimer;

pub fn due_timers(timers: &[PluginTimer], now: i64, enabled: bool) -> Vec<PluginTimer> {
    let mut due = timers
        .iter()
        .filter(|timer| enabled && timer.deadline <= now)
        .cloned()
        .collect::<Vec<_>>();
    due.sort_by(|left, right| (left.deadline, &left.id).cmp(&(right.deadline, &right.id)));

    due
}

pub fn next_due_timer(
    timers: &[PluginTimer],
    now: i64,
    enabled: bool,
    after: Option<(i64, &str)>,
) -> Option<PluginTimer> {
    let mut due = due_timers(timers, now, enabled);
    let index = after
        .and_then(|after| {
            due.iter()
                .position(|timer| (timer.deadline, timer.id.as_str()) > after)
        })
        .unwrap_or(0);

    (!due.is_empty()).then(|| due.remove(index))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn clock_input_selects_due_timers_without_resetting_deadlines_during_downtime_or_disable() {
        let timer = PluginTimer {
            id: "stable".into(),
            deadline: 100,
            origin_sequence: 1,
            payload: Default::default(),
        };
        let timers = vec![timer.clone()];

        assert!(due_timers(&timers, 99, true).is_empty());
        assert!(due_timers(&timers, 1000, false).is_empty());
        assert_eq!(due_timers(&timers, 1000, true), vec![timer]);
        assert_eq!(timers[0].deadline, 100);
        assert_eq!(crate::retry_delay(1), 250);
        assert_eq!(crate::retry_delay(u32::MAX), 60_000);
    }

    #[test]
    fn fair_selection_wraps_and_handles_equal_deadlines_and_removed_timers() {
        let timers = ["a", "b", "c"].map(|id| PluginTimer {
            id: id.into(),
            deadline: 10,
            origin_sequence: 1,
            payload: Default::default(),
        });

        assert_eq!(
            next_due_timer(&timers, 20, true, None),
            Some(timers[0].clone())
        );
        assert_eq!(
            next_due_timer(&timers, 20, true, Some((10, "a"))),
            Some(timers[1].clone())
        );
        assert_eq!(
            next_due_timer(&timers, 20, true, Some((10, "c"))),
            Some(timers[0].clone())
        );
        assert_eq!(
            next_due_timer(&timers[1..], 20, true, Some((10, "a"))),
            Some(timers[1].clone())
        );
        assert!(next_due_timer(&timers, 9, true, None).is_none());
        assert!(next_due_timer(&timers, 20, false, None).is_none());
    }
}
