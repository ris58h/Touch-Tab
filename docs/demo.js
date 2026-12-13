async function preferredStyle() {
  const hints = navigator.userAgentData;
  if (hints && hints.platform === "macOS" && hints.getHighEntropyValues) {
    try {
      const { platformVersion } = await hints.getHighEntropyValues(["platformVersion"]);
      if (platformVersion) {
        const [major, minor] = platformVersion.split(".").map(Number);
        return (major === 10 && minor === 15) || major === 11 || major === 12
          ? "real" : "abstract";
      }
    } catch {
      // The browser can deny access to the OS version.
    }
  }

  // Modern Macs can report 10.15 or 10_15_7 indefinitely. Treat those as unknown.
  const mac = navigator.userAgent.match(/Macintosh; Intel Mac OS X ([\d._]+)/);
  if (mac && navigator.maxTouchPoints <= 1) {
    const [major, minor, patch] = mac[1].split(/[._]/).map(Number);
    if (major === 11 || major === 12 || (major === 10 && minor === 15 && patch < 7)) {
      return "real";
    }
  }
  return "abstract";
}

async function setupDemo() {
  const video = document.querySelector("video");
  const status = document.querySelector(".demo-status span");
  let loadingTimer;
  const styles = document.querySelectorAll("[data-style]");
  const vertical = matchMedia("(max-width: 480px), (orientation: portrait)");
  const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");
  let style = await preferredStyle();

  function finishLoading(message = "") {
    clearTimeout(loadingTimer);
    video.removeAttribute("aria-busy");
    status.textContent = message;
  }

  function frameReady() {
    if (!video.seeking && video.readyState >= video.HAVE_CURRENT_DATA) {
      finishLoading();
    }
  }

  video.addEventListener("loadeddata", frameReady);
  video.addEventListener("seeked", frameReady);
  video.addEventListener("error", () => finishLoading("Couldn’t load the demo."));

  function showDemo() {
    const orientation = vertical.matches ? "vertical" : "horizontal";
    clearTimeout(loadingTimer);
    video.setAttribute("aria-busy", "true");
    status.textContent = "";
    // Avoid flashing the spinner when switching to a cached video.
    loadingTimer = setTimeout(() => {
      status.textContent = "Loading demo…";
    }, 120);
    video.autoplay = !reducedMotion.matches;
    video.src = `demo-${style}-${orientation}.mp4`;
    // Start on a frame that shows both the gesture and the app switcher.
    video.currentTime = 1.4;

    for (const button of styles) {
      button.setAttribute("aria-pressed", button.dataset.style === style);
    }
  }

  for (const button of styles) {
    button.addEventListener("click", () => {
      if (style === button.dataset.style) return;
      style = button.dataset.style;
      showDemo();
    });
  }

  // addListener also works in Catalina's Safari 13.
  vertical.addListener(showDemo);
  reducedMotion.addListener(showDemo);

  showDemo();
  document.querySelector("figcaption").hidden = false;
}

setupDemo();
