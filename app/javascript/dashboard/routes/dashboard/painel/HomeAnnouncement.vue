<script setup>
// "Comunicado" on the home page: a notice KzNet support writes for the whole team in
// Aparência, with an optional picture and link
defineProps({
  announcement: { type: Object, required: true },
});
</script>

<template>
  <div
    class="flex flex-col sm:flex-row gap-4 p-5 rounded-2xl bg-n-brand/10 outline outline-1 -outline-offset-1 outline-n-brand/30"
  >
    <img
      v-if="announcement.image_url"
      :src="announcement.image_url"
      alt=""
      class="w-full sm:w-48 max-h-40 object-cover rounded-xl"
    />
    <div class="flex flex-col gap-2 min-w-0">
      <span
        class="flex items-center gap-2 text-label-small font-medium text-n-brand"
      >
        <span class="i-lucide-megaphone size-4" />
        {{ $t('HOME.ANNOUNCEMENT') }}
      </span>
      <h2 v-if="announcement.title" class="text-heading-2 text-n-slate-12">
        {{ announcement.title }}
      </h2>
      <p
        v-if="announcement.text"
        class="mb-0 text-body-main text-n-slate-12 whitespace-pre-line"
      >
        {{ announcement.text }}
      </p>
      <a
        v-if="announcement.link_url"
        :href="announcement.link_url"
        target="_blank"
        rel="noopener noreferrer"
        class="self-start text-sm font-medium text-n-brand hover:underline"
      >
        {{ announcement.link_label || $t('HOME.ANNOUNCEMENT_LINK') }}
      </a>
    </div>
  </div>
</template>
