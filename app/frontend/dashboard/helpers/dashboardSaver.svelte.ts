import type { DashboardConfig, DashboardDetails } from "../../types";
import { RequestError, saveDashboard } from "./requestHandler";

export type SaveStatus = "idle" | "pending" | "saving" | "error" | "conflict";

const SAVE_DELAY_MS = 3000;
const RETRY_DELAY_MS = 10000;

// Saves the dashboard a short while after the last change, one request at a time. Each save sends the updated_at
// returned by the previous one, so saves must not overlap or they would be rejected as conflicting with each other.
export class DashboardSaver {
  status: SaveStatus = $state("idle");

  #updatedAt: string;
  #getData: () => [DashboardConfig, DashboardDetails];
  #timeout: number | null = null;
  #inFlight = false;
  #dirty = false;
  #flushRequested = false;
  #cancelled = false;

  constructor(updatedAt: string, getData: () => [DashboardConfig, DashboardDetails]) {
    this.#updatedAt = updatedAt;
    this.#getData = getData;
  }

  // After a conflict the changes can no longer be saved, so there is nothing to protect by blocking navigation
  get hasUnsavedChanges() {
    return this.status === "pending" || this.status === "saving" || this.status === "error";
  }

  schedule() {
    if (this.#cancelled) {
      return;
    }

    this.#dirty = true;

    // An in-flight save reschedules itself when it finishes, and a failed save already has a retry scheduled
    if (this.#inFlight || this.status === "error") {
      return;
    }

    this.status = "pending";
    this.#startTimer(SAVE_DELAY_MS);
  }

  // Saves any scheduled changes immediately rather than waiting for the delay
  flush() {
    if (this.#cancelled || !this.#dirty) {
      return;
    }

    if (this.#inFlight) {
      this.#flushRequested = true;
      return;
    }

    this.#save();
  }

  // Stops all future saves, e.g. once the dashboard has been deleted
  cancel() {
    this.#cancelled = true;
    this.#clearTimer();
    this.status = "idle";
  }

  #save() {
    this.#clearTimer();
    this.#dirty = false;
    this.#flushRequested = false;
    this.#inFlight = true;
    this.status = "saving";

    const [dashboardConfig, details] = this.#getData();

    saveDashboard(dashboardConfig, details, this.#updatedAt)
      .then((body) => {
        this.#updatedAt = body.updated_at;
        this.#inFlight = false;

        if (this.#cancelled) {
          return;
        }

        if (this.#dirty && this.#flushRequested) {
          this.#save();
        } else if (this.#dirty) {
          this.status = "pending";
          this.#startTimer(SAVE_DELAY_MS);
        } else {
          this.status = "idle";
        }
      })
      .catch((error) => {
        console.error("Failed to save dashboard", error);
        this.#inFlight = false;

        if (this.#cancelled) {
          return;
        }

        // Someone else has saved the dashboard since it was loaded. Saving again would fail the same way, so stop until the page is reloaded.
        if (error instanceof RequestError && error.status === 409) {
          this.#cancelled = true;
          this.status = "conflict";
          return;
        }

        this.#dirty = true;
        this.status = "error";
        this.#startTimer(RETRY_DELAY_MS);
      });
  }

  #startTimer(delay: number) {
    this.#clearTimer();
    this.#timeout = setTimeout(() => {
      this.#timeout = null;
      this.#save();
    }, delay);
  }

  #clearTimer() {
    if (this.#timeout !== null) {
      clearTimeout(this.#timeout);
      this.#timeout = null;
    }
  }
}
