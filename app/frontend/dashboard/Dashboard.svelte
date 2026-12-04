<script lang="ts">
import { untrack } from "svelte";
import type { ChartConfig, DashboardDetails, DashboardTabConfig, TabFilters } from "../types.d.ts";
import Filter from "./components/Filter.svelte";
import ChartWrapper from "./dashboardElements/ChartWrapper.svelte";
import TabEditor from "./editors/TabEditor.svelte";
import { deleteDashboard, saveDashboard } from "./helpers/requestHandler";
import Tabs from "./Tabs.svelte";

const callingScript = document.querySelector<HTMLElement>("[data-dashboard-config]") as HTMLElement;

let tabs = $state<DashboardTabConfig[]>(
  JSON.parse(callingScript.dataset.dashboardConfig as string),
);
let details = $state<DashboardDetails>({
  name: callingScript.dataset.dashboardName ?? "",
  description: callingScript.dataset.dashboardDescription ?? "",
});
// Restored when editing finishes with a blank name, matching what the server keeps
let lastValidName = details.name as string;
const dashboardsIndexPath = callingScript.dataset.dashboardsIndexPath as string;
const canEdit = callingScript.dataset.canEdit === "true";
const canDangerouslyUseSql = callingScript.dataset.canDangerouslyUseSql === "true";

let selectedTab = $state<string>((tabs[0] as DashboardTabConfig).id);
let selectedTabConfig = $derived(tabs.find(dashboard => dashboard.id === selectedTab) as DashboardTabConfig);

// untrack: these just define the default state and aren't meant to be tracked
let tabFilters: TabFilters = $state(untrack(() => ({
  date_from: selectedTabConfig.date_from,
  date_to: selectedTabConfig.date_to,
})));

let justAddedChartId: string | null = $state(null);
let editingEnabled: boolean = $state(false);

const finishEditing = () => {
  if (!details.name?.trim()) {
    details.name = lastValidName;
  }

  editingEnabled = false;
}

let confirmDeleteDashboard: boolean = $state(false);
let deletingDashboard: boolean = $state(false);
let deleteDashboardError: boolean = $state(false);

const onDeleteDashboard = () => {
  deletingDashboard = true;

  deleteDashboard()
    .then(() => {
      // Stop any pending autosave retry from recreating requests against the deleted dashboard
      if (saveTimeout !== null) {
        clearTimeout(saveTimeout);
        saveTimeout = null;
      }

      window.location.href = dashboardsIndexPath;
    })
    .catch(error => {
      deletingDashboard = false;
      deleteDashboardError = true;
      console.error("Failed to delete dashboard", error);
    });
}

let saving: boolean = $state(false);
let saveError: boolean = $state(false);

const selectTab = (tab: string) => {
  justAddedChartId = null;
  selectedTab = tab;
  tabFilters = {
    date_from: selectedTabConfig.date_from,
    date_to: selectedTabConfig.date_to,
  };
}

const newTab = (newTitle: string | null = null) => {
  let id = crypto.randomUUID();
  tabs.push({
    id: id,
    title: newTitle ?? `Tab ${tabs.length + 1}`,
    description: "",
    children: [],
  });
  selectedTab = id;
}

const addChart = () => {
  const uuid = crypto.randomUUID();
  justAddedChartId = uuid;

  selectedTabConfig.children.push({
    id: uuid,
    type: "line",
    title: "New chart",
    time_series: "weekly",
    datasets: [{
      id: crypto.randomUUID(),
      type: "visits",
      label: "Dataset 1",
    }],
  })
}
const deleteChart = (index: number) => {
  selectedTabConfig.children.splice(index, 1);
}

const duplicateChart = (index: number) => {
  const newChart = $state.snapshot(selectedTabConfig.children[index]) as ChartConfig;
  // Note: the datasets in the new chart will have the same ids as the datasets in the copied chart, but this isn't problematic because datasets are never referenced directly apart from their chart.
  newChart.id = crypto.randomUUID();
  justAddedChartId = newChart.id;
  newChart.title = `Copy of ${newChart.title}`

  selectedTabConfig.children.splice(index + 1, 0, newChart);
}

const moveChartUp = (index: number) => {
  if (index === 0) {
    return;
  }

  const thisChart = selectedTabConfig.children[index];

  selectedTabConfig.children[index] = selectedTabConfig.children[index - 1] as ChartConfig;
  selectedTabConfig.children[index - 1] = thisChart as ChartConfig;
}

const moveChartDown = (index: number) => {
  if (index >= selectedTabConfig.children.length - 1) {
    return;
  }

  const thisChart = selectedTabConfig.children[index];

  selectedTabConfig.children[index] = selectedTabConfig.children[index + 1] as ChartConfig;
  selectedTabConfig.children[index + 1] = thisChart as ChartConfig;
}

const onDelete = () => {
  const currentIndex = tabs.indexOf(selectedTabConfig);

  if (tabs.length <= 1) {
    newTab("Tab 1");
  } else {
    const nextIndex = currentIndex === 0 ? 1 : currentIndex - 1;
    selectedTab = (tabs[nextIndex] as DashboardTabConfig).id;
  }

  tabs.splice(currentIndex, 1);
}

let saveTimeout: number | null = null;
const save = () => {
  saving = true;

  if (saveTimeout !== null) {
    clearTimeout(saveTimeout);
    saveTimeout = null;
  }

  if (details.name?.trim()) {
    lastValidName = details.name.trim();
  }

  saveDashboard(tabs, details)
    .then(() => {
      saving = false;
      saveError = false;
    })
    .catch(error => {
      saving = false;
      saveError = true;
      console.error("Failed to save dashboard", error);

      saveTimeout = setTimeout(() => {
        save();
        saveTimeout = null;
      }, 10000)
    });
}

let isMounted = false;
$effect(() => {
  if (!isMounted) {
    // Deep read tabs and details so they're marked as dependencies
    JSON.stringify([tabs, details]);

    isMounted = true;

    return;
  }

  save();
});
</script>

<div class="sm:sticky z-20 h-0 top-4 w-max ml-auto -mb-4 sm:mb-0">
  {#if editingEnabled}
    <button type="button" onclick={finishEditing} class="mt-4 sm:mt-0">
      Finish editing
    </button>
  {:else if canEdit}
    <button type="button" onclick={() => (editingEnabled = true)} class="mt-4 sm:mt-0">
      Enable editing
    </button>
  {/if}
</div>

<section class="flex flex-col gap-4 pt-4 pb-2">
  <a href={dashboardsIndexPath} class="text-sm text-night-700 w-max">← All dashboards</a>

  {#if editingEnabled}
    <Filter model={details} key="name" trimOnBlur showClear={false}>
      Dashboard name
    </Filter>
    {#if !details.name?.trim()}
      <p class="-mt-2 help-text text-dawn-700">A dashboard needs a name. Changes to the name are not saved while it is empty.</p>
    {/if}

    <Filter
      type="contenteditable"
      model={details}
      key="description"
      placeholder="Enter a description for this dashboard"
      trimOnBlur
    >
      Dashboard description
    </Filter>

    <div class="flex gap-2 mt-2">
      {#if confirmDeleteDashboard}
        <button type="button" class="bg-dawn-100" disabled={deletingDashboard} onclick={onDeleteDashboard}>Yes, delete this dashboard and all its tabs</button>
        <button type="button" class="ghost text-gray-600" disabled={deletingDashboard} onclick={() => (confirmDeleteDashboard = false)}>Cancel</button>
      {:else}
        <button type="button" class="bg-dawn-100" onclick={() => (confirmDeleteDashboard = true)}>Delete this dashboard</button>
      {/if}
    </div>
    {#if deleteDashboardError}
      <p class="-mt-2 help-text text-dawn-700">Something went wrong when trying to delete the dashboard. Please try again.</p>
    {/if}
  {:else}
    <h1 class="text-night-950 text-2xl font-semibold">{details.name}</h1>
    {#if details.description}
      <p class="-mt-3 whitespace-pre-wrap text-gray-600">{details.description}</p>
    {/if}
  {/if}
</section>

<Tabs
  dashboards={tabs}
  selectedTab={selectedTab}
  selectTab={selectTab}
  newTab={newTab}
/>
<main class="w-full mx-auto flex flex-col gap-4 pt-4">
  {#if saving}
    <div class="fixed bottom-2 right-2 z-10 p-2 bg-ice-50 border border-ice-200 text-ice-700">
      <p>Saving your changes...</p>
    </div>
  {:else if saveError}
    <div class="fixed bottom-2 right-2 z-10 p-2 bg-dawn-50 border border-dawn-200 text-dawn-700">
      <p>Something went wrong when trying to save the dashboard. Retrying in 10 seconds...</p>
    </div>
  {/if}

  {#if editingEnabled}
    <div class="flex flex-col gap-4 bg-white p-4">
      {#key selectedTab}
        <TabEditor tabConfig={selectedTabConfig} {onDelete} />
      {/key}
    </div>
  {:else}
    <div class="z-10 border border-night-50 gap-4 flex flex-col md:flex-row justify-between items-center md:items-start bg-white p-4 sm:sticky top-0">
      <div class="grow flex flex-col gap-4">
        {#if !editingEnabled}
          {#if selectedTabConfig.description}
            <p class="whitespace-pre-wrap">{selectedTabConfig.description}</p>
          {/if}

          <div class="flex flex-wrap gap-2 justify-center sm:justify-start items-center">
            <div class="flex gap-2 items-center sm:contents">
              Showing data from
              <Filter type="date" model={tabFilters} key="date_from">
                <span class="sr-only">Date from</span>
              </Filter>
            </div>
            <div class="flex gap-2 items-center sm:contents">
              to
              <Filter type="date" model={tabFilters} key="date_to">
                <span class="sr-only">Date to</span>
              </Filter>
            </div>
          </div>
        {/if}
      </div>
    </div>
  {/if}

  {#each selectedTabConfig?.children as chartConfig, index (chartConfig.id)}
    <ChartWrapper
      {canDangerouslyUseSql}
      {chartConfig}
      {editingEnabled}
      {tabFilters}
      startOpen={justAddedChartId === chartConfig.id}
      onDelete={() => deleteChart(index)}
      onDuplicate={() => duplicateChart(index)}
      onMoveUp={index !== 0 ? (() => moveChartUp(index)) : null}
      onMoveDown={index !== selectedTabConfig.children.length - 1 ? (() => moveChartDown(index)) : null}
      onSave={(newChartConfig) => selectedTabConfig.children[index] = newChartConfig}
    />
  {/each}

  {#if editingEnabled}
    <div class="flex justify-center items-center py-8 mt-8 border border-dashed border-black/20">
      <button type="button" onclick={addChart}>Add chart</button>
    </div>
  {/if}
</main>
