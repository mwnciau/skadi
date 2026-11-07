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
const _addEventListener = _window.addEventListener;

type SkadiOptions = {
  // The URI for the current page to be appended to view-specific demographic data
  uri: string;
  // The URL to send data to
  endpoint: string;
  // The view's view_token
  view: string;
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

const options = (_document.querySelector("meta[name=skadi]") as HTMLMetaElement).dataset as SkadiOptions;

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

const observer = new PerformanceObserver((entryList) => {
  for (const entry of entryList.getEntries()) {
    if (entry.entryType === "paint") {
      if (entry.name === "first-contentful-paint") {
        addDemographic("FCP", bucketise(entry.startTime, [1000, 1800, 3000, 4500]), true);
      }
    } else {
      // The largest contentful paint is triggered multiple times during a page load, so we keep the latest. Entries are sorted by start time.
      largestContentfulPaint = entry.startTime;
    }
  }
});

const observe = (type: string) => observer.observe({ type, buffered: true });
observe("paint");
observe("largest-contentful-paint");

// Always send a beacon on page load to send the FCP and also verify the view
_addEventListener("load", queueRequest);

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

_addEventListener("pagehide", () => {
  addDemographic("LCP", bucketise(largestContentfulPaint, [1500, 2500, 4000, 6000]), true);

  // Flags that the page is unloading so the beacon sends the exit page
  useExitPage = true;
  sendRequest();
});

_addEventListener("visibilitychange", () => {
  // Ensure any queued beacon is sent immediately if the user switches tab
  if (requestTimeout) {
    sendRequest();
  }
});

_window.skadi = {
  event: (name: string, properties: Record<string, unknown> = {}, sensitive: boolean) => {
    events.push({ name, properties, sensitive });
    queueRequest();
  },
  demographic: (name: string, value: string, actionSpecific: boolean) => {
    addDemographic(name, value, actionSpecific);
    queueRequest();
  },
  consent: (newConsent: Consent) => {
    consent = newConsent;
    sendRequest();
  },
};
