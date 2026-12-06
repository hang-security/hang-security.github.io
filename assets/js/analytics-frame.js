"use strict";

(() => {
  if (parent === window) return;

  let measurementId;
  let ready = false;
  window.dataLayer = [];
  function gtag() {
    window.dataLayer.push(arguments);
  }

  window.startAcademicAnalytics = (id, pageLocation, pageReferrer, pageTitle) => {
    const page = new URL(pageLocation, location.origin);
    if (measurementId || !/^G-[A-Z0-9]+$/.test(id) || page.origin !== location.origin || page.search || page.hash) return;

    measurementId = id;
    // The tag's automatic events see a clean URL, a source domain and an empty document.
    history.replaceState(null, "", page.pathname);
    document.title = pageTitle;
    Object.defineProperty(document, "referrer", { value: pageReferrer });

    gtag("consent", "default", {
      analytics_storage: "granted",
      ad_storage: "denied",
      ad_user_data: "denied",
      ad_personalization: "denied",
    });
    gtag("js", new Date());
    gtag("config", measurementId, {
      page_location: page.href,
      page_referrer: pageReferrer,
      page_title: pageTitle,
      allow_google_signals: false,
      allow_ad_personalization_signals: false,
      allow_enhanced_conversions: false,
      cookie_domain: "none",
      cookie_flags: "SameSite=Lax;Secure",
    });

    const script = document.createElement("script");
    script.async = true;
    script.addEventListener("load", () => { ready = true; }, { once: true });
    script.referrerPolicy = "no-referrer";
    script.src = `https://www.googletagmanager.com/gtag/js?id=${encodeURIComponent(measurementId)}`;
    document.head.append(script);
  };

  window.isAcademicAnalyticsReady = () => ready;

  window.sendAcademicAnalytics = (name, params, onSent) => {
    if (!measurementId) return;
    const options = { ...JSON.parse(params), send_to: measurementId };
    if (onSent) options.event_callback = onSent;
    gtag("event", name, options);
  };
})();
