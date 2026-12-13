// Restore the choice before the first paint. In System mode the browser
// keeps the stylesheet in sync with the OS, even without JavaScript.
const darkTheme = document.getElementById("dark-theme");
const themeMedia = { system: darkTheme.media, light: "not all", dark: "all" };
const themeKey = "touch-tab-theme";
let theme = "system";

try {
  const saved = localStorage.getItem(themeKey);
  if (saved === "light" || saved === "dark") theme = saved;
} catch {
  // Storage can be unavailable in private browsing.
}
darkTheme.media = themeMedia[theme];

document.addEventListener("DOMContentLoaded", () => {
  const switcher = document.querySelector(".theme");
  switcher.querySelector(`[value="${theme}"]`).checked = true;
  switcher.addEventListener("change", event => {
    darkTheme.media = themeMedia[event.target.value];
    try {
      localStorage.setItem(themeKey, event.target.value);
    } catch {
      // Keep the selection for this page even when storage is blocked.
    }
  });
  switcher.hidden = false;
});
