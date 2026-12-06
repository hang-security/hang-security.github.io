"use strict";

const themeToggle = document.querySelector("[data-theme-toggle]");
if (themeToggle) {
  const systemTheme = window.matchMedia("(prefers-color-scheme: dark)");
  const isDark = () => (document.documentElement.dataset.theme || (systemTheme.matches ? "dark" : "light")) === "dark";
  function updateThemeButton() {
    const dark = isDark();
    themeToggle.setAttribute("aria-pressed", String(dark));
    themeToggle.title = dark ? themeToggle.dataset.lightLabel : themeToggle.dataset.darkLabel;
  }

  themeToggle.addEventListener("click", () => {
    const preference = isDark() ? "light" : "dark";
    document.documentElement.dataset.theme = preference;
    try {
      localStorage.setItem("academic-site-theme", preference);
    } catch {
      // The current page still uses the chosen theme.
    }
    updateThemeButton();
  });

  if (systemTheme.addEventListener) systemTheme.addEventListener("change", updateThemeButton);
  else systemTheme.addListener(updateThemeButton);
  updateThemeButton();
  themeToggle.hidden = false;
}

const publications = document.querySelector("[data-publications]");
if (publications) {
  const form = publications.querySelector("[data-filters]");
  const count = publications.querySelector("[data-result-count]");
  const emptyState = publications.querySelector("[data-no-results]");
  const groups = Array.from(publications.querySelectorAll("[data-year-group]"));
  const normalize = (value) => value.normalize("NFKD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
  const papers = groups.map((group) => ({
    group,
    entries: Array.from(group.querySelectorAll("[data-paper]"), (paper) => {
      const metadata = [".publication-title", ".publication-authors", ".publication-venue", ".publication-classification"]
        .map((selector) => paper.querySelector(selector)?.textContent || "");
      return { paper, text: normalize([...metadata, paper.dataset.venueName, paper.dataset.keywords].join(" ")) };
    }),
  }));

  function filterPublications() {
    const query = normalize(form.elements.q.value).trim().split(/\s+/).filter(Boolean);
    const year = form.elements.year.value;
    const type = form.elements.type.value;
    const language = form.elements.language.value;
    const firstOrCorresponding = form.elements.first_or_corresponding.checked;
    const venue = form.elements.venue?.value;
    const research = form.elements.research?.value;
    let visible = 0;

    for (const { group, entries } of papers) {
      let groupCount = 0;
      for (const { paper, text } of entries) {
        const matches = (!year || paper.dataset.year === year) &&
          (!type || paper.dataset.type === type) &&
          (!language || paper.dataset.language === language) &&
          (!venue || paper.dataset.venue === venue) &&
          (!research || paper.dataset.research.split(" ").includes(research)) &&
          (!firstOrCorresponding || paper.dataset.ownerFirstOrCorresponding === "true") &&
          query.every((word) => text.includes(word));
        paper.hidden = !matches;
        if (matches) groupCount++;
      }
      group.hidden = groupCount === 0;
      visible += groupCount;
    }
    count.textContent = `${count.dataset.label} · ${visible}`;
    emptyState.hidden = visible !== 0;
  }

  form.addEventListener("input", filterPublications);
  form.addEventListener("change", filterPublications);
  form.addEventListener("submit", (event) => event.preventDefault());
  form.addEventListener("reset", () => requestAnimationFrame(filterPublications));
  const filtersToggle = form.querySelector("[data-filter-toggle]");
  filtersToggle.addEventListener("click", () => {
    const expanded = filtersToggle.getAttribute("aria-expanded") === "true";
    filtersToggle.setAttribute("aria-expanded", String(!expanded));
  });
  form.hidden = false;
  count.hidden = false;
  filterPublications();
}

for (const button of document.querySelectorAll("[data-copy]")) {
  const article = button.closest("article");
  const disclosure = article.querySelector("[data-bibtex]");
  const citation = disclosure.querySelector("code");
  const status = article.querySelector("[data-copy-status]");

  button.addEventListener("click", async () => {
    status.textContent = "";
    try {
      await navigator.clipboard.writeText(citation.textContent);
      status.textContent = button.dataset.success;
      button.dispatchEvent(new Event("academic:bibtex-copied", { bubbles: true }));
    } catch {
      disclosure.open = true;
      const range = document.createRange();
      range.selectNodeContents(citation);
      const selection = window.getSelection();
      selection.removeAllRanges();
      selection.addRange(range);
      status.textContent = button.dataset.failure;
    }
  });
  button.hidden = false;
}

const emailContact = document.querySelector("[data-email-contact]");
if (emailContact) {
  const button = emailContact.querySelector("[data-copy-email]");
  const field = emailContact.querySelector("[data-email-value]");
  const status = emailContact.querySelector("[data-email-status]");
  button.addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(field.value);
      field.hidden = true;
      status.textContent = button.dataset.success;
      button.dispatchEvent(new Event("academic:email-copied", { bubbles: true }));
    } catch {
      field.hidden = false;
      field.focus();
      field.select();
      status.textContent = button.dataset.failure;
    }
  });
  button.hidden = false;
}

const header = document.querySelector(".site-header");
const menu = header.querySelector("[data-mobile-menu]");
const menuButton = menu.querySelector("summary");
const navLinks = [...header.querySelectorAll("[data-section-link]")];
const homeSections = [...document.querySelectorAll(".home-section[id]")];
const sectionAnchors = new Set(navLinks.map((link) => link.dataset.sectionLink));
const navSections = homeSections.filter((section) => sectionAnchors.has(section.id));

function closeMenu() {
  if (!menu.open) return;
  menu.open = false;
  menuButton.focus({ preventScroll: true });
}

menu.addEventListener("click", (event) => {
  if (event.target.closest("a")) closeMenu();
});
document.addEventListener("keydown", (event) => {
  if (event.key === "Escape") closeMenu();
});
document.addEventListener("click", (event) => {
  if (!header.contains(event.target)) menu.open = false;
});

function readingSection(sections) {
  if (window.scrollY > 0 && Math.ceil(window.scrollY + window.innerHeight) >= document.documentElement.scrollHeight) {
    return sections.at(-1);
  }
  const readingLine = header.getBoundingClientRect().bottom + Math.min(window.innerHeight * 0.15, 105);
  return sections.findLast((section) => section.getBoundingClientRect().top <= readingLine);
}

if (navSections.length) {
  let activeAnchor;
  let pending = false;

  function updateNavigation() {
    pending = false;
    const anchor = (readingSection(navSections) || navSections[0]).id;
    if (anchor === activeAnchor) return;
    activeAnchor = anchor;
    for (const link of navLinks) {
      if (link.dataset.sectionLink === anchor) link.setAttribute("aria-current", "location");
      else link.removeAttribute("aria-current");
    }
  }

  function scheduleNavigationUpdate() {
    if (pending) return;
    pending = true;
    requestAnimationFrame(updateNavigation);
  }

  window.addEventListener("scroll", scheduleNavigationUpdate, { passive: true });
  window.addEventListener("resize", scheduleNavigationUpdate);
  window.addEventListener("load", scheduleNavigationUpdate);
  updateNavigation();
}

const languageLink = header.querySelector("[data-language-switch]");
const languageUrl = languageLink.href;
function updateLanguageLink() {
  const onHome = homeSections.length > 0;
  const url = new URL(languageUrl);
  if (onHome) {
    const currentSection = readingSection(homeSections);
    if (currentSection && currentSection !== homeSections[0]) url.hash = currentSection.id;
  } else if (window.location.hash && document.getElementById(window.location.hash.slice(1))) {
    url.hash = window.location.hash;
  }
  languageLink.href = url.href;
}
languageLink.addEventListener("focus", updateLanguageLink);
languageLink.addEventListener("click", updateLanguageLink);
languageLink.addEventListener("contextmenu", updateLanguageLink);

const sidebar = document.querySelector(".profile");
if (sidebar && document.body.dataset.homeLayout !== "b") {
  function updateStickyFit() {
    const fits = sidebar.offsetHeight + header.offsetHeight + 56 <= window.innerHeight;
    sidebar.toggleAttribute("data-sticky-fit", fits);
  }
  if ("ResizeObserver" in window) new ResizeObserver(updateStickyFit).observe(sidebar);
  window.addEventListener("resize", updateStickyFit);
  updateStickyFit();
}
