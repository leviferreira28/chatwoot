<script setup>
import { computed, onBeforeUnmount, watch } from 'vue';
import { useMapGetter } from 'dashboard/composables/store';
import { format } from 'date-fns';
import SupportAccessAPI from 'dashboard/api/supportAccess';
import Button from 'dashboard/components-next/button/Button.vue';

// "Modo suporte": a Super Admin entered this account from the panel (Acessar como suporte).
// The access ends at support_expires_at; leaving early or at the end goes back to the panel.
const SUPER_ADMIN_PATH = '/super_admin';

const currentUser = useMapGetter('getCurrentUser');
const accountId = useMapGetter('getCurrentAccountId');

const membership = computed(() =>
  (currentUser.value?.accounts || []).find(
    account => account.id === accountId.value
  )
);
const expiresAt = computed(() => membership.value?.support_expires_at);
const endsAt = computed(() =>
  expiresAt.value ? format(new Date(expiresAt.value * 1000), 'HH:mm') : ''
);

let endTimer = null;

const leave = async () => {
  try {
    await SupportAccessAPI.leave();
  } finally {
    window.location.href = SUPER_ADMIN_PATH;
  }
};

watch(
  expiresAt,
  value => {
    clearTimeout(endTimer);
    if (!value) return;
    endTimer = setTimeout(leave, Math.max(value * 1000 - Date.now(), 0));
  },
  { immediate: true }
);

onBeforeUnmount(() => clearTimeout(endTimer));
</script>

<template>
  <div
    v-if="expiresAt"
    class="flex flex-wrap items-center justify-center gap-x-3 gap-y-1 px-4 py-1.5 bg-n-amber-9 text-n-slate-12 text-label-small"
  >
    <span class="i-lucide-life-buoy size-4 shrink-0" />
    <span>
      {{
        $t('SUPPORT_ACCESS.BANNER', {
          account: membership.name,
          time: endsAt,
        })
      }}
    </span>
    <Button
      :label="$t('SUPPORT_ACCESS.LEAVE')"
      icon="i-lucide-log-out"
      slate
      xs
      @click="leave"
    />
  </div>
</template>
