// Before the page is drawn: the theme the visitor chose here, else the one of their system.
const theme = {
  dark: matchMedia("(prefers-color-scheme: dark)"),
  get chosen() {
    try {
      return localStorage.getItem("theme");
    } catch {
      return null;
    }
  },
  get isDark() {
    return this.chosen ? this.chosen === "dark" : this.dark.matches;
  },
  show() {
    document.documentElement.dataset.theme = this.isDark ? "dark" : "light";
    for (const meta of document.querySelectorAll("meta[name=theme-color]")) meta.content = this.isDark ? "#101012" : "#ffffff";
    // The pictures of the app follow too.
    for (const dark of document.querySelectorAll("source[data-dark]")) dark.media = this.isDark ? "all" : "not all";
  },
  toggle() {
    const next = this.isDark ? "light" : "dark";
    try {
      // The same as the system: follows it again.
      if ((next === "dark") === this.dark.matches) localStorage.removeItem("theme");
      else localStorage.setItem("theme", next);
    } catch {}
    this.show();
  },
};
theme.show();
theme.dark.addEventListener("change", () => theme.show());
document.addEventListener("DOMContentLoaded", () => {
  theme.show();
  document.querySelector(".theme").addEventListener("click", () => theme.toggle());
});
