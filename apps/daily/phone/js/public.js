// The arrow of the public pages goes to the page before, when that was one of Daily's. Otherwise it is an ordinary link.
document.getElementById("back").addEventListener("click", (e) => {
  if (!window.navigation?.canGoBack || e.ctrlKey || e.metaKey || e.shiftKey) return;
  e.preventDefault();
  history.back();
});
