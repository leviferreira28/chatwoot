<script setup>
import { nextTick, onMounted, ref } from 'vue';

// The contract's pages drawn with pdf.js, so it reads the same on any phone (mobile browsers
// don't show PDFs inline). Loaded only here.
const props = defineProps({
  url: { type: String, required: true },
  headers: { type: Object, default: () => ({}) },
});

const container = ref(null);
const isLoading = ref(true);
const hasError = ref(false);

const renderPages = async pdf => {
  const width = container.value.clientWidth;
  const ratio = window.devicePixelRatio || 1;
  for (let number = 1; number <= pdf.numPages; number += 1) {
    // eslint-disable-next-line no-await-in-loop
    const page = await pdf.getPage(number);
    const scale = width / page.getViewport({ scale: 1 }).width;
    const viewport = page.getViewport({ scale: scale * ratio });
    const canvas = document.createElement('canvas');
    canvas.width = viewport.width;
    canvas.height = viewport.height;
    canvas.className = 'w-full mb-3 rounded-lg shadow-sm bg-white';
    container.value.appendChild(canvas);
    // eslint-disable-next-line no-await-in-loop
    await page.render({ canvasContext: canvas.getContext('2d'), viewport })
      .promise;
  }
};

onMounted(async () => {
  try {
    const pdfjs = await import('pdfjs-dist');
    const worker = await import('pdfjs-dist/build/pdf.worker.min.mjs?url');
    pdfjs.GlobalWorkerOptions.workerSrc = worker.default;
    const pdf = await pdfjs.getDocument({
      url: props.url,
      httpHeaders: props.headers,
    }).promise;
    isLoading.value = false;
    await nextTick();
    await renderPages(pdf);
  } catch (error) {
    isLoading.value = false;
    hasError.value = true;
  }
});
</script>

<template>
  <div>
    <p v-if="isLoading" class="py-8 text-center text-body-main text-n-slate-11">
      {{ $t('SIGNATURE.LOADING_DOCUMENT') }}
    </p>
    <p v-if="hasError" class="py-4 text-center text-body-main text-n-ruby-11">
      {{ $t('SIGNATURE.DOCUMENT_ERROR') }}
    </p>
    <div
      ref="container"
      class="max-h-[70vh] overflow-y-auto p-2 rounded-xl bg-n-alpha-2"
    />
  </div>
</template>
