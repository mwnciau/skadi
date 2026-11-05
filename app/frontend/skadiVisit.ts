window.addEventListener("load", () => {
  const skadi = window.skadi;
  skadi?.demographic("Timezone", Intl.DateTimeFormat().resolvedOptions().timeZone);
  skadi?.demographic("Locale", Intl.NumberFormat().resolvedOptions().locale);
  skadi?.demographic("Screen size", `${window.innerWidth}x${window.innerHeight}`);
  skadi?.demographic("Input device", window.matchMedia("(pointer: fine)").matches ? "mouse" : "touch");
});
