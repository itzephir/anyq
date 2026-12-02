(() => {
  let theme =
    document.documentElement.dataset.previewTheme ||
    new URLSearchParams(location.search).get("theme");
  try {
    theme ||= localStorage.getItem("anyq-theme");
  } catch {}
  const system = matchMedia("(prefers-color-scheme: light)");
  const preference = theme === "light" || theme === "dark" ? theme : "system";
  if (preference === "system") theme = system.matches ? "light" : "dark";
  document.documentElement.dataset.themePreference = preference;
  document.documentElement.dataset.theme = theme;
  system.addEventListener("change", (event) => {
    if (document.documentElement.dataset.themePreference !== "system") return;
    document.documentElement.dataset.theme = event.matches ? "light" : "dark";
    document.dispatchEvent(new CustomEvent("anyq:themechange"));
  });
})();
