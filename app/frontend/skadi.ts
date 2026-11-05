// Define these non-constant variables first so the minifier can group all the consts together
let demographics: SkadiDemographic[] = [];
let events: SkadiEvent[] = [];
let largestContentfulPaint: number = -1;
let requestTimeout: number | null | undefined;
let exitPage: string | undefined;
let useExitPage: boolean = false;

type Consent = {
  cookie?: boolean;
  anonymity_set?: boolean;
  user?: boolean;
};

// biome-ignore lint/correctness/noUnusedVariables: this is actually used, but hidden by the weird window variable
interface Window {
  skadi?: {
    event: (name: string, properties: Record<string, unknown>, sensitive?: boolean) => void;
    demographic: (name: string, value: string, actionSpecific?: boolean) => void;
    consent: (newConsent: Consent) => void;
  };
}

let consent: Consent = {};

// The minifier doesn't automatically shorten these variables, so we make a local variable to force it to
const _window = window;
const _document = document;

type SkadiOptions = {
  // The URI for the current page to be appended to view-specific demographic data
  uri: string;
  // The URL to send data to
  endpoint: string;
  // The view's view_token
  view: string;
  // Whether to send visit demographics
  visit?: "1" | null;
};

type SkadiDemographic = {
  uri?: string;
  name: string;
  value: string;
};

type SkadiEvent = {
  name: string;
  properties: Record<string, unknown>;
  sensitive: boolean;
};

const options: SkadiOptions = {
  // @ts-expect-error currentScript is not null because we control how this script is included
  ...(_document.currentScript.dataset as SkadiOptions),
};

const queueRequest = () => {
  requestTimeout ??= setTimeout(sendRequest, 500);
};

const sendRequest = () => {
  if (requestTimeout) {
    clearTimeout(requestTimeout);
    requestTimeout = null;
  }

  const result = navigator.sendBeacon(
    options.endpoint,
    new Blob(
      [
        JSON.stringify({
          view: options.view,
          demographics,
          events,
          consent,
          ...(useExitPage && { exit_page: exitPage }),
        }),
      ],
      { type: "application/json" },
    ),
  );

  // If the beacon was succesfully sent
  if (result) {
    demographics = [];
    events = [];
    consent = {};

    // Note: no need to set useExitPage here as it is only set as the page is being unloaded.
  }
};

const bucketise = (value: number, buckets: [number, number, number, number]): string | null => {
  // Zero or negative values should not be appearing so are likely an edge-case browser behaviour we can discard
  if (value <= 0) {
    return null;
  }

  if (value < buckets[0]) {
    return `< ${buckets[0]}ms`;
  }

  for (let i = 1; i < buckets.length; i++) {
    if (value <= (buckets[i] as number)) {
      return `${buckets[i - 1]}ms to ${buckets[i]}ms`;
    }
  }

  return `> ${buckets[3]}ms`;
};

const addDemographic = (name: string, value: string | boolean | null, actionSpecific: boolean = false) => {
  if (value === null) {
    return;
  }

  const demographic: SkadiDemographic = { name, value: value.toString() };

  if (actionSpecific) {
    demographic.uri = options.uri;
  }

  demographics.push(demographic);
};

// The largest contentful paint is triggered multiple times during a page load, so we need to use the Observer API to keep track of each LCP as the page loads.
new PerformanceObserver((entryList) => {
  const entries = entryList.getEntries();
  const lastEntry = entries.at(-1);
  if (lastEntry) {
    largestContentfulPaint = lastEntry.startTime;
  }
}).observe({ type: `largest-contentful-paint`, buffered: true });

new PerformanceObserver((entryList, observer) => {
  const paintTiming = entryList.getEntriesByName(`first-contentful-paint`)[0];

  if (paintTiming) {
    addDemographic("FCP", bucketise(paintTiming.startTime, [1000, 1800, 3000, 4500]), true);
    observer.disconnect();
  }
}).observe({ type: "paint", buffered: true });

_window.addEventListener("load", () => {
  if (options.visit === "1") {
    addDemographic("Timezone", Intl.DateTimeFormat().resolvedOptions().timeZone);
    addDemographic("Locale", Intl.NumberFormat().resolvedOptions().locale);
    addDemographic("Screen size", `${_window.innerWidth}x${_window.innerHeight}`);
    addDemographic("Input device", _window.matchMedia("(pointer: fine)").matches ? "mouse" : "touch");
  }

  // Always send a beacon on page load to send the FCP and also verify the view
  queueRequest();
});

// Track clicks to detect when the user leaves the page
_document.addEventListener("click", (event: MouseEvent) => {
  const link = (event.target as Element | null)?.closest("a");

  if (link?.href) {
    const isNewTab = link.target === "_blank" || event.ctrlKey || event.metaKey;

    if (!isNewTab) {
      exitPage = link.href;
    }
  }
});

_window.addEventListener("pagehide", () => {
  addDemographic("LCP", bucketise(largestContentfulPaint, [1500, 2500, 4000, 6000]), true);

  // Flags that the page is unloading so the beacon sends the exit page
  useExitPage = true;
  sendRequest();
});

_window.addEventListener("visibilitychange", () => {
  // Ensure any queued beacon is sent immediately if the user switches tab
  if (requestTimeout) {
    sendRequest();
  }
});

_window.skadi = {
  event: (name: string, properties: Record<string, unknown> = {}, sensitive: boolean = false) => {
    events.push({ name, properties, sensitive });
    queueRequest();
  },
  demographic: (name: string, value: string, actionSpecific: boolean = false) => {
    addDemographic(name, value, actionSpecific);
    queueRequest();
  },
  consent: (newConsent: Consent) => {
    consent = newConsent;
    sendRequest();
  },
};
