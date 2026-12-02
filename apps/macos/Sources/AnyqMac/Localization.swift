import Foundation

/// Graphical-interface translations; protocol and CLI text remain English.
enum Localization {
    static func text(_ key: String, language: String) -> String {
        let table = language == "ru" ? russian : english
        return table[key] ?? english[key] ?? key
    }

    static let english = [
        "topic_autostart": "Topic autostart", "inherited": "Inherited", "slots": "slots",
        "remove_login": "Remove login registration",
        "language_en": "English", "language_ru": "Русский",
        "capacity": "Capacity", "queue": "Local queue", "topics": "Topics", "all_topics": "All topics",
        "search_topics": "Find a topic", "search_tasks": "Find a task", "tasks": "Current tasks",
        "running": "Running", "queued": "Queued", "loading": "Connecting…", "live": "Live",
        "stale": "Stale data", "error": "Unavailable", "refresh": "Refresh", "reconnect": "Reconnect",
        "settings": "Settings", "open": "Open window", "quit": "Quit anyq", "close": "Close",
        "close_window": "Close window",
        "empty": "No current tasks", "empty_hint": "Tasks appear here when they join a topic.",
        "no_topics": "No topics", "no_results": "No matching tasks", "no_topic_results": "No matching topics",
        "details": "Task details", "membership": "Required topics", "order": "Registration order",
        "autostart": "Saved autostart", "stopped": "Explicitly stopped", "yes": "Yes", "no": "No",
        "ownership": "Running tasks hold resource slots until explicitly completed.",
        "database": "Database", "automatic": "Automatic selection", "path": "Database path",
        "choose": "Choose…", "effective": "Effective source", "appearance": "Appearance",
        "theme": "Theme", "system": "System", "light": "Light", "dark": "Dark", "language": "Language",
        "save": "Save", "cancel": "Cancel", "login": "Start default daemon at login",
        "login_hint": "Applies immediately, independently of these preferences.",
        "retry": "Retry", "source_default": "Platform default", "source_override": "Panel override",
        "source_environment": "ANYQ_DB", "source_configuration": "Shared configuration",
        "missing": "The selected database does not exist.", "incompatible": "This database is incompatible.",
        "limit": "The queue exceeds the observation limit.", "preferences": "Panel preferences could not be read.",
        "unavailable": "The queue cannot be reached. Check its daemon and selected path.",
        "updated": "Last update", "more": "View all topics", "save_error": "Could not save preferences",
        "login_error": "Could not change login registration", "service_error": "The observation helper disconnected.",
        "help": "anyq Help", "hide": "Hide anyq", "hide_others": "Hide Others", "show_all": "Show All",
        "edit": "Edit", "copy": "Copy", "paste": "Paste", "cut": "Cut", "select_all": "Select All",
        "window": "Window", "minimize": "Minimize", "zoom": "Zoom"
    ]

    static let russian = [
        "topic_autostart": "Автозапуск топика", "inherited": "По умолчанию", "slots": "слотов",
        "remove_login": "Удалить запуск при входе",
        "language_en": "English", "language_ru": "Русский",
        "capacity": "Вместимость", "queue": "Локальная очередь", "topics": "Топики", "all_topics": "Все топики",
        "search_topics": "Найти топик", "search_tasks": "Найти задачу", "tasks": "Текущие задачи",
        "running": "Выполняются", "queued": "В очереди", "loading": "Подключение…", "live": "Подключено",
        "stale": "Устаревшие данные", "error": "Недоступно", "refresh": "Обновить", "reconnect": "Подключиться",
        "settings": "Настройки", "open": "Открыть окно", "quit": "Завершить anyq", "close": "Закрыть",
        "close_window": "Закрыть окно",
        "empty": "Нет текущих задач", "empty_hint": "Задачи появятся здесь после добавления в топик.",
        "no_topics": "Нет топиков", "no_results": "Задачи не найдены", "no_topic_results": "Топики не найдены",
        "details": "Сведения о задаче", "membership": "Необходимые топики", "order": "Порядок регистрации",
        "autostart": "Автозапуск при создании", "stopped": "Остановлена вручную", "yes": "Да", "no": "Нет",
        "ownership": "Выполняющиеся задачи занимают слоты до явного завершения.",
        "database": "База данных", "automatic": "Автоматический выбор", "path": "Путь к базе",
        "choose": "Выбрать…", "effective": "Текущий источник", "appearance": "Оформление",
        "theme": "Тема", "system": "Системная", "light": "Светлая", "dark": "Тёмная", "language": "Язык",
        "save": "Сохранить", "cancel": "Отмена", "login": "Запускать daemon при входе в систему",
        "login_hint": "Применяется сразу и не зависит от сохранения настроек.",
        "retry": "Повторить", "source_default": "Системный путь", "source_override": "Выбор панели",
        "source_environment": "ANYQ_DB", "source_configuration": "Общие настройки",
        "missing": "Выбранная база данных не существует.", "incompatible": "Эта база данных несовместима.",
        "limit": "Очередь превышает допустимый размер для просмотра.", "preferences": "Не удалось прочитать настройки панели.",
        "unavailable": "Очередь недоступна. Проверьте daemon и выбранный путь.",
        "updated": "Последнее обновление", "more": "Все топики", "save_error": "Не удалось сохранить настройки",
        "login_error": "Не удалось изменить запуск при входе", "service_error": "Подключение к модулю наблюдения потеряно.",
        "help": "Справка anyq", "hide": "Скрыть anyq", "hide_others": "Скрыть остальные", "show_all": "Показать все",
        "edit": "Правка", "copy": "Скопировать", "paste": "Вставить", "cut": "Вырезать", "select_all": "Выбрать всё",
        "window": "Окно", "minimize": "Свернуть", "zoom": "Масштабировать"
    ]
}
