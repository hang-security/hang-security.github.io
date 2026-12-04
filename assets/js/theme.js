(() => {
  try {
    const saved = localStorage.getItem("academic-site-theme");
    if (saved === "light" || saved === "dark") document.documentElement.dataset.theme = saved;
  } catch {
    // CSS continues to honor the operating system's preference.
  }
})();
