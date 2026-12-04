import type { ChartConfig, ChartFilters, DashboardConfig, DashboardDetails, RawResponse, TabFilters } from "../../types";

const callingScript = document.querySelector<HTMLElement>("[data-dashboard-config]");
const fetchDataPath = callingScript?.dataset?.fetchDataPath as string;
const updateDashboardPath = callingScript?.dataset?.updateDashboardPath as string;
const deleteDashboardPath = callingScript?.dataset?.deleteDashboardPath as string;

const csrfParam = (document.querySelector("meta[name=csrf-param]") as HTMLMetaElement)?.content;
const csrfToken = (document.querySelector("meta[name=csrf-token]") as HTMLMetaElement)?.content;

export class RequestError extends Error {
  status: number;

  constructor(message: string, status: number) {
    super(message);
    this.status = status;
  }
}

const handleResponseError = (response: Response) => {
  return response.text().then((text) => {
    let body = null;
    if (text) {
      try {
        body = JSON.parse(text);
      } catch {}
    }

    if (!response.ok) {
      throw new RequestError(body?.error ?? `Request failed with status ${response.status}\n${text}`, response.status);
    }

    return body;
  });
};

export const fetchChartData = (chart: string | ChartConfig, tabFilters: TabFilters, chartFilters: ChartFilters): Promise<RawResponse> => {
  const queryVars: Record<string, unknown> = {
    [csrfParam]: csrfToken,
  };

  if (tabFilters.date_from) {
    queryVars.date_from = tabFilters.date_from;
  }
  if (tabFilters.date_to) {
    queryVars.date_to = tabFilters.date_to;
  }
  if (chartFilters.page) {
    queryVars.page = chartFilters.page;
  }
  if (typeof chart === "string") {
    queryVars.chart_id = chart;
  } else {
    queryVars.configuration = chart;
  }

  return fetch(fetchDataPath, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
    },
    body: JSON.stringify(queryVars),
  }).then(handleResponseError);
};

export const saveDashboard = (
  dashboardConfig: DashboardConfig,
  details: DashboardDetails,
  updatedAt: string,
): Promise<{ updated_at: string }> => {
  return fetch(updateDashboardPath, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      [csrfParam]: csrfToken,
      // A blank name is left out so the server keeps the previous one rather than rejecting the whole save
      name: details.name?.trim() || undefined,
      description: details.description ?? "",
      configuration: dashboardConfig,
      // The server rejects the save if the dashboard has been changed since this version
      updated_at: updatedAt,
    }),
  }).then(handleResponseError);
};

export const deleteDashboard = () => {
  return fetch(deleteDashboardPath, {
    method: "DELETE",
    headers: {
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      [csrfParam]: csrfToken,
    }),
  }).then(handleResponseError);
};
