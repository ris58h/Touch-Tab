function setupDemo() {
  const video = document.querySelector("video");
  const status = document.querySelector(".demo-status span");
  let loadingTimer;
  const vertical = matchMedia("(max-width: 480px), (orientation: portrait)");
  const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");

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
    video.src = `demo-abstract-${orientation}.mp4`;
    // Start on a frame that shows both the gesture and the app switcher.
    video.currentTime = 1.4;
  }

  // addListener also works in Catalina's Safari 13.
  vertical.addListener(showDemo);
  reducedMotion.addListener(showDemo);

  showDemo();
}

setupDemo();
