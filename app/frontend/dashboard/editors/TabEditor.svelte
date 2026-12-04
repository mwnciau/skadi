<script lang="ts">
import type { DashboardTabConfig } from "../../types.d.ts";
import Filter from "../components/Filter.svelte";

const {tabConfig, onDelete} : {
  tabConfig: DashboardTabConfig;
  onDelete: () => void;
} = $props();

let confirmDelete: boolean = $state(false);
</script>

<Filter
  model={tabConfig}
  key="title"
  allowEmpty
  trimOnBlur
  showClear={false}
>
  Tab name
</Filter>

<Filter
  type="contenteditable"
  model={tabConfig}
  key="description"
  placeholder="Enter a description for this tab"
  trimOnBlur
>
  Tab description
</Filter>

<Filter
  type="date"
  model={tabConfig}
  key="date_from"
>
  Default date from
</Filter>

<Filter
  type="date"
  model={tabConfig}
  key="date_to"
>
  Default date to
</Filter>

<div class="flex gap-2 mt-4">
  {#if confirmDelete}
    <button type="button" class="bg-dawn-100" onclick={onDelete}>Yes, delete this tab and all its charts</button>
    <button type="button" class="ghost text-gray-600" onclick={() => (confirmDelete = false)}>Cancel</button>
  {:else}
    <button type="button" class="bg-dawn-100" onclick={() => (confirmDelete = true)}>Delete this tab</button>
  {/if}
</div>
