// Runs before the page is drawn, so that the right theme is there from the start. The choice itself is kept with the data;
// this is only a copy for the next opening.
(() => {
  const NAME = "inktop-daily-theme";
  const dark = matchMedia("(prefers-color-scheme: dark)");
  let choice = "phone";
  try {
    choice = localStorage.getItem(NAME) ?? "phone";
  } catch {
    // Storage is blocked: follow the phone until the data is read.
  }
  const show = () => {
    const isDark = choice === "dark" || (choice !== "light" && dark.matches);
    document.documentElement.className = isDark ? "dark" : "light";
    document.querySelector('meta[name="theme-color"]').content = isDark ? "#232323" : "#ececec";
  };
  dark.addEventListener("change", show);
  show();
  window.inktopDailyTheme = (next) => {
    if (next === choice) return;
    choice = next;
    show();
    try {
      localStorage.setItem(NAME, next);
    } catch {
      // Only costs a moment of the wrong theme at the next opening.
    }
  };
})();
