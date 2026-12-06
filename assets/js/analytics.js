"use strict";

(() => {
  const config = document.getElementById("academic-analytics");
  const { measurementId, origin, pagePath, framePath } = config.dataset;
  if (location.origin !== origin || !/^G-[A-Z0-9]+$/.test(measurementId) || navigator.webdriver) return;

  const notice = document.getElementById("analytics-notice");
  const preferences = document.querySelector("[data-analytics-preferences]");
  const allow = notice.querySelector("[data-analytics-allow]");
  const deny = notice.querySelector("[data-analytics-deny]");
  const storageKey = "academic-site-analytics";
  const disableKey = `ga-disable-${measurementId}`;
  const pageLocation = new URL(pagePath, origin).href;
  const referrer = (() => {
    try {
      const url = new URL(document.referrer);
      return /^https?:$/.test(url.protocol) ? url.origin : "";
    } catch {
      return "";
    }
  })();

  let consent;
  try {
    consent = localStorage.getItem(storageKey);
  } catch {
    // Visitors can still make a choice for this page.
  }

  let frame;
  let send;
  let searchTimer;
  let activeSince = null;
  let engagementMs = 0;
  const pending = [];

  function showNotice(show) {
    notice.hidden = !show;
    preferences.setAttribute("aria-expanded", String(show));
    notice.querySelector("[data-analytics-reject]").hidden = consent === "granted";
    notice.querySelector("[data-analytics-withdraw]").hidden = consent !== "granted";
  }

  function startAnalytics() {
    if (frame) return;

    // The tag sees an empty document instead of the page's URLs, links, and forms.
    const isolatedFrame = document.createElement("iframe");
    isolatedFrame.className = "analytics-frame";
    isolatedFrame.setAttribute("aria-hidden", "true");
    isolatedFrame.tabIndex = -1;
    isolatedFrame.title = "Google Analytics";
    isolatedFrame.referrerPolicy = "no-referrer";
    isolatedFrame.src = framePath;
    isolatedFrame.addEventListener("load", () => {
      if (frame !== isolatedFrame || consent !== "granted") return;

      const context = isolatedFrame.contentWindow;
      if (!context.startAcademicAnalytics) return;
      context.startAcademicAnalytics(measurementId, pageLocation, referrer, document.title);
      send = (name, parameters, onSent) => context.sendAcademicAnalytics(name, JSON.stringify(parameters), onSent);
      for (const [name, parameters] of pending.splice(0)) send(name, parameters);
    }, { once: true });
    frame = isolatedFrame;
    document.body.append(frame);
  }

  function stopAnalytics() {
    clearTimeout(searchTimer);
    activeSince = null;
    engagementMs = 0;
    pending.length = 0;
    if (frame) {
      frame.contentWindow[disableKey] = true;
      frame.remove();
      frame = null;
      send = null;
    }
    for (const cookie of ["_ga", `_ga_${measurementId.slice(2)}`]) {
      const expired = `${cookie}=; Max-Age=0; Path=/; Secure; SameSite=Lax`;
      document.cookie = expired;
      document.cookie = `${expired}; Domain=${location.hostname}`;
    }
  }

  function choose(value, remember) {
    consent = value;
    if (remember) {
      try {
        localStorage.setItem(storageKey, value);
      } catch {
        // Keep the current page's choice if storage is unavailable.
      }
    }
    if (consent === "granted") {
      updateEngagement();
      startAnalytics();
    } else stopAnalytics();
    showNotice(false);
  }

  function updateEngagement() {
    const now = performance.now();
    if (activeSince !== null) engagementMs += now - activeSince;
    activeSince = consent === "granted" && document.visibilityState === "visible" && document.hasFocus() ? now : null;
  }

  function track(name, parameters = {}, onSent) {
    if (consent !== "granted") return;
    updateEngagement();
    const duration = Math.floor(engagementMs);
    if (duration) {
      parameters.engagement_time_msec = duration;
      engagementMs -= duration;
    } else if (name === "user_engagement") return;
    if (send) send(name, parameters, onSent);
    else if (pending.length < 32) pending.push([name, parameters]);
  }

  window.addEventListener("focus", updateEngagement);
  window.addEventListener("blur", updateEngagement);
  document.addEventListener("visibilitychange", () => {
    if (document.visibilityState === "hidden") track("user_engagement");
    else updateEngagement();
  });
  window.addEventListener("pagehide", () => track("user_engagement"));

  function paperParameters(element) {
    const paper = element.closest("[data-analytics-paper]");
    if (!paper) return null;
    return {
      paper_id: paper.dataset.analyticsPaper,
      venue: paper.dataset.analyticsVenue || "unknown",
      publication_year: paper.dataset.analyticsYear || "unknown",
      ccf_rank: paper.dataset.analyticsCcf || "unclassified",
    };
  }

  const paperActions = new Set(["paper_doi_click", "paper_pdf_click", "paper_code_click"]);
  const siteActions = new Set(["email_click", "dblp_click", "orcid_click", "scholar_click", "view_all_publications", "language_switch"]);
  function handleLink(event) {
    if (consent !== "granted" || (event.type === "auxclick" && event.button !== 1)) return;
    const link = event.target.closest("a[data-analytics-event]");
    if (!link) return;
    const name = link.dataset.analyticsEvent;
    if (!paperActions.has(name) && !siteActions.has(name)) return;

    const parameters = paperActions.has(name) ? paperParameters(link) : {};
    if (!parameters) return;
    if (name === "language_switch") parameters.target_language = link.hreflang === "zh-CN" ? "zh" : "en";

    // Allow ordinary same-tab clicks to dispatch before the analytics frame is destroyed.
    const unloads = event.type === "click" && event.button === 0 && !event.defaultPrevented &&
      !event.metaKey && !event.ctrlKey && !event.shiftKey && !event.altKey &&
      (!link.target || link.target === "_self") && !link.hasAttribute("download") &&
      /^https?:$/.test(link.protocol);
    if (!unloads || !frame?.contentWindow.isAcademicAnalyticsReady?.()) {
      track(name, parameters);
      return;
    }

    event.preventDefault();
    const destination = link.href;
    let navigated = false;
    function navigate() {
      if (navigated) return;
      navigated = true;
      clearTimeout(deadline);
      // The child document can be discarded before it receives its own pagehide.
      frame?.contentWindow.dispatchEvent(new PageTransitionEvent("pagehide"));
      location.assign(destination);
    }
    const deadline = setTimeout(navigate, 180);
    track(name, parameters, navigate);
  }

  document.addEventListener("click", handleLink);
  document.addEventListener("auxclick", handleLink);
  document.addEventListener("academic:bibtex-copied", (event) => {
    const parameters = paperParameters(event.target);
    if (parameters) track("bibtex_copy", parameters);
  });
  document.addEventListener("academic:email-copied", () => track("email_copy"));

  const filters = document.querySelector("[data-filters]");
  if (filters) {
    const facets = new Set(["year", "type", "language", "venue", "research", "first_or_corresponding"]);
    filters.addEventListener("change", (event) => {
      const name = event.target.name;
      if (facets.has(name)) track("publication_filter", { filter_type: name });
    });
    filters.addEventListener("input", (event) => {
      if (consent !== "granted" || event.target.name !== "q") return;
      clearTimeout(searchTimer);
      searchTimer = setTimeout(() => track("publication_filter", { filter_type: "search" }), 400);
    });
    filters.addEventListener("reset", () => {
      clearTimeout(searchTimer);
      track("publication_filter", { filter_type: "reset" });
    });
  }

  preferences.hidden = false;
  preferences.addEventListener("click", () => {
    showNotice(notice.hidden);
    if (!notice.hidden) deny.focus();
  });
  allow.addEventListener("click", () => {
    choose("granted", true);
    preferences.focus({ preventScroll: true });
  });
  deny.addEventListener("click", () => {
    choose("denied", true);
    preferences.focus({ preventScroll: true });
  });
  window.addEventListener("storage", (event) => {
    if (event.key === storageKey && consent !== event.newValue) choose(event.newValue, false);
  });

  if (consent === "granted") {
    updateEngagement();
    startAnalytics();
  } else if (consent !== "denied") showNotice(true);
})();
