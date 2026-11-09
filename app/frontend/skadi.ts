// biome-ignore lint/correctness/noUnusedVariables: this is actually used, but hidden by the weird window variable
interface Window {
  skadi?: {
    event: (name: string, properties: Record<string, unknown>, sensitive?: boolean) => void;
    demographic: (name: string, value: string, actionSpecific?: boolean) => void;
    consent: (newConsent: Consent) => void;
  };
}

type Consent = {
  cookie?: boolean;
  anonymity_set?: boolean;
  user?: boolean;
};

type SkadiOptions = {
  // The URI for the current page to be appended to view-specific demographic data
  uri: string;
  // The URL to send data to
  endpoint: string;
  // The view's view_token
  view?: string;
  user?: string;
};

type SkadiDemographic = {
  uri?: string;
  name: string;
  value: string;
};

type SkadiEvent = {
  name: string;
  properties: Record<string, unknown>;
  sensitive: boolean | undefined;
};

// Define these non-constant variables first so the minifier can group all the consts together
let demographics: SkadiDemographic[] = [];
let events: SkadiEvent[] = [];
let largestContentfulPaint: number = -1;
let requestTimeout: number | null | undefined;
let exitPage: string | undefined;
let options: SkadiOptions;
let turboLoaded: boolean | undefined;

let consent: Consent | undefined;

// The minifier doesn't automatically shorten these variables, so we make a local variable to force it to
const _window = window;
const _document = document;
const _addEventListener = _window.addEventListener;

const setOptions = () => {
  options = ((_document.querySelector("meta[name=skadi]") as HTMLMetaElement)?.dataset ?? {}) as SkadiOptions;
};
setOptions();

const queueRequest = () => {
  requestTimeout ??= setTimeout(sendRequest, 500);
};

const sendRequest = (useExitPage = false) => {
  if (requestTimeout) {
    clearTimeout(requestTimeout);
    requestTimeout = null;
  }

  if (!options.view && !consent) {
    return;
  }

  const result = navigator.sendBeacon(
    options.endpoint,
    new Blob(
      [
        JSON.stringify({
          view: options.view,
          user: options.user,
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
    consent = undefined;
  }
};

const toNext100 = (value: number): string | null => {
  return value > 0 ? `${Math.ceil(value / 100) * 100}ms` : null;
};

const addDemographic = (name: string, value: string | boolean | null, actionSpecific: boolean = false) => {
  if (!options.view || value === null) {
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
        addDemographic("FCP", toNext100(entry.startTime), true);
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

// Queue a beacon on page load to send the FCP and also verify the view
_addEventListener("load", queueRequest);

_addEventListener("turbo:load", () => {
  if (!turboLoaded) {
    turboLoaded = true;
    return;
  }

  // Send a final request for the previous page
  sendRequest(true);

  exitPage = undefined;
  setOptions();

  // Queue a beacon to verify the new view if it is tracked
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

_addEventListener("pagehide", () => {
  if (!turboLoaded) {
    addDemographic("LCP", toNext100(largestContentfulPaint), true);
  }

  sendRequest(true);
});

_addEventListener("visibilitychange", () => {
  // Ensure any queued beacon is sent immediately if the user switches tab
  if (requestTimeout) {
    sendRequest();
  }
});

_window.skadi = {
  event: (name: string, properties: Record<string, unknown> = {}, sensitive: boolean | undefined) => {
    if (options.view) {
      events.push({ name, properties, sensitive });
      queueRequest();
    }
  },
  demographic: (name: string, value: string, actionSpecific: boolean | undefined) => {
    addDemographic(name, value, actionSpecific);
    queueRequest();
  },
  consent: (newConsent: Consent) => {
    consent = newConsent;
    sendRequest();
  },
};
