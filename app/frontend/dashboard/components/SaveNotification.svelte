<script lang="ts">
import type { SaveStatus } from "../helpers/dashboardSaver.svelte";

const { status }: { status: SaveStatus } = $props();
</script>

{#if status === "pending" || status === "saving"}
  <div class="fixed bottom-2 right-2 z-10 p-2 bg-ice-50 border border-ice-200 text-ice-700">
    <p>Saving your changes...</p>
  </div>
{:else if status === "error"}
  <div class="fixed bottom-2 right-2 z-10 p-2 bg-dawn-50 border border-dawn-200 text-dawn-700">
    <p>Something went wrong when trying to save the dashboard. Retrying in 10 seconds...</p>
  </div>
{:else if status === "conflict"}
  <div role="alert" class="fixed bottom-2 right-2 z-10 p-2 max-w-md flex flex-col gap-2 bg-dawn-50 border border-dawn-200 text-dawn-700">
    <p>Someone else has changed this dashboard. Reload to see their changes. Your recent changes have not been saved.</p>
    <button type="button" class="self-end" onclick={() => window.location.reload()}>Reload</button>
  </div>
{/if}
