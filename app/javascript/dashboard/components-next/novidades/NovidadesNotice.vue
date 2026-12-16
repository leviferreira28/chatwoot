<script setup>
import { nextTick, onMounted, ref } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import { useNovidadesNews } from 'dashboard/composables/useNovidadesNews';
import { useGuidedTour } from 'dashboard/composables/useGuidedTour';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// On signing in (each page load), a notice of the "Novidades" the agent hasn't seen; it
// comes back on the next sign-in until the agent opens them
const LIST_SIZE = 6;
const NOVIDADES_ROUTE = 'kz_novidades';

const route = useRoute();
const router = useRouter();
const { unseen, markSeen } = useNovidadesNews();
const { isOpen: isTourOpen } = useGuidedTour();
const dialogRef = ref(null);

const openNovidades = () => {
  dialogRef.value.close();
  markSeen();
  router.push({ name: NOVIDADES_ROUTE, params: route.params });
};

onMounted(async () => {
  await nextTick();
  if (
    !unseen.value.length ||
    isTourOpen.value ||
    route.name === NOVIDADES_ROUTE
  ) {
    return;
  }
  dialogRef.value.open();
});
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('NOVIDADES.NOTICE.TITLE', { count: unseen.length })"
    :description="$t('NOVIDADES.NOTICE.DESCRIPTION')"
    :confirm-button-label="$t('NOVIDADES.NOTICE.OPEN')"
    :cancel-button-label="$t('NOVIDADES.NOTICE.LATER')"
    @confirm="openNovidades"
  >
    <ul class="flex flex-col gap-1.5 m-0 p-0 list-none">
      <li
        v-for="entry in unseen.slice(0, LIST_SIZE)"
        :key="entry.key"
        class="flex items-start gap-2"
      >
        <span
          class="mt-0.5 size-4 flex-shrink-0"
          :class="
            entry.kind === 'fix'
              ? 'i-lucide-wrench text-n-amber-11'
              : 'i-lucide-sparkles text-n-blue-11'
          "
        />
        <span class="text-body-main text-n-slate-12">
          {{ $t(`NOVIDADES.ENTRIES.${entry.key}.TITLE`) }}
        </span>
      </li>
    </ul>
    <p
      v-if="unseen.length > LIST_SIZE"
      class="mt-2 mb-0 text-label-small text-n-slate-11"
    >
      {{ $t('NOVIDADES.NOTICE.MORE', { count: unseen.length - LIST_SIZE }) }}
    </p>
  </Dialog>
</template>
