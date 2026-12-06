"use strict";

(() => {
  if (location.origin !== "https://hang-security.github.io") return;

  try {
    localStorage.removeItem("academic-site-analytics");
  } catch {
    // Browser settings can disable access to local storage.
  }

  try {
    for (const cookie of document.cookie.split(";")) {
      const name = cookie.split("=", 1)[0].trim();
      if (!/^_ga(?:_[A-Z0-9]+)?$/.test(name)) continue;

      const expired = `${name}=; Max-Age=0; Path=/; Secure; SameSite=Lax`;
      document.cookie = expired;
      document.cookie = `${expired}; Domain=${location.hostname}`;
    }
  } catch {
    // Browser settings can disable access to cookies.
  }
})();
