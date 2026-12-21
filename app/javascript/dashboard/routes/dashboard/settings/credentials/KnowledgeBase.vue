<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import KnowledgeArticlesAPI from 'dashboard/api/knowledgeArticles';
import { readPdfText } from 'dashboard/helper/pdfText';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import KnowledgeArticleRow from './KnowledgeArticleRow.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';

// "Base de conhecimento": what the assistant consults to answer agents, and what the AI agents
// read (always in their prompt, or by consulta). Standard messages are already consulted
// directly, so they are not copied here.
const ACCEPTED_FILES = '.pdf,.txt,.md,.csv,.docx';
const URL_PLACEHOLDER = 'https://';
const AGENT_MODES = ['search', 'always', 'assistant'];
const SITE_DEFAULT_PAGES = 100;
const SITE_MAX_PAGES = 300;
const FORMATS = ['text', 'json'];
const AGENT_DEFAULTS = {
  agent_mode: 'search',
  agents: '',
  category: '',
  group_name: '',
  keywords: '',
  priority: 40,
  content_format: 'text',
  active: true,
};

const { t } = useI18n();

const articles = ref([]);
const isLoading = ref(false);
const busyId = ref(null);
const dialogRef = ref(null);
const isSaving = ref(false);
const mode = ref('text');
const editing = ref(null);
const URL_DEFAULTS = { url: '', wholeSite: false, pages: SITE_DEFAULT_PAGES };
const form = ref({
  title: '',
  content: '',
  ...URL_DEFAULTS,
  ...AGENT_DEFAULTS,
});
const importInput = ref(null);
const isImporting = ref(false);
const selectedFile = ref(null);
const search = ref('');
const selectedIds = ref([]);
const isDeleting = ref(false);

const filtered = computed(() => {
  const term = search.value.trim().toLowerCase();
  if (!term) return articles.value;
  return articles.value.filter(article =>
    `${article.title} ${article.source_url || ''} ${article.content}`
      .toLowerCase()
      .includes(term)
  );
});

const load = async () => {
  isLoading.value = true;
  try {
    const { data } = await KnowledgeArticlesAPI.get();
    articles.value = data.payload;
  } finally {
    isLoading.value = false;
  }
};

const openNew = newMode => {
  mode.value = newMode;
  editing.value = null;
  form.value = { title: '', content: '', ...URL_DEFAULTS, ...AGENT_DEFAULTS };
  selectedFile.value = null;
  dialogRef.value.open();
};

const openEdit = article => {
  mode.value = 'text';
  editing.value = article;
  form.value = {
    title: article.title,
    content: article.content,
    ...URL_DEFAULTS,
    agent_mode: article.agent_mode,
    agents: article.agents.join(', '),
    category: article.category || '',
    group_name: article.group_name || '',
    keywords: article.keywords,
    priority: article.priority,
    content_format: article.content_format,
    active: article.active,
  };
  dialogRef.value.open();
};

const onFile = event => {
  [selectedFile.value] = event.target.files;
};

const errorOf = error =>
  error?.response?.data?.message ||
  error?.response?.data?.error ||
  t('KNOWLEDGE_BASE.ERROR');

const createFromFile = async () => {
  const file = selectedFile.value;
  if (!file.name.toLowerCase().endsWith('.pdf')) {
    return KnowledgeArticlesAPI.uploadFile({ file, title: form.value.title });
  }
  const content = await readPdfText(file);
  if (!content) throw new Error(t('KNOWLEDGE_BASE.PDF_EMPTY'));
  return KnowledgeArticlesAPI.create({
    source: 'file',
    file_name: file.name,
    content,
    title: form.value.title,
  });
};

// The typed article and what the AI agents need from it
const articlePayload = () => ({
  title: form.value.title,
  content: form.value.content,
  agent_mode: form.value.agent_mode,
  agents: form.value.agents
    .split(',')
    .map(agent => agent.trim())
    .filter(Boolean),
  category: form.value.category || null,
  group_name: form.value.group_name || null,
  keywords: form.value.keywords,
  priority: Number(form.value.priority),
  content_format: form.value.content_format,
  active: form.value.active,
});

// One page, or the whole site in the background; the mode (e.g. only the assistant) goes too
const createFromUrl = () =>
  KnowledgeArticlesAPI.create({
    source: form.value.wholeSite ? 'site' : 'url',
    url: form.value.url,
    title: form.value.wholeSite ? undefined : form.value.title,
    limit: form.value.wholeSite ? form.value.pages : undefined,
    knowledge_article: { agent_mode: form.value.agent_mode },
  });

const pickImport = () => importInput.value.click();

const importFile = async event => {
  const [file] = event.target.files;
  event.target.value = '';
  if (!file) return;
  isImporting.value = true;
  try {
    const { data } = await KnowledgeArticlesAPI.importJson(file);
    useAlert(t('KNOWLEDGE_BASE.IMPORTED', data));
    await load();
  } catch (error) {
    useAlert(errorOf(error));
  } finally {
    isImporting.value = false;
  }
};

const save = async () => {
  isSaving.value = true;
  try {
    if (editing.value) {
      await KnowledgeArticlesAPI.update(editing.value.id, {
        knowledge_article: articlePayload(),
      });
    } else if (mode.value === 'file') {
      await createFromFile();
    } else if (mode.value === 'url') {
      await createFromUrl();
    } else {
      await KnowledgeArticlesAPI.create({
        knowledge_article: articlePayload(),
      });
    }
    dialogRef.value.close();
    useAlert(
      form.value.wholeSite
        ? t('KNOWLEDGE_BASE.SITE_STARTED')
        : t('KNOWLEDGE_BASE.SAVED')
    );
    await load();
  } catch (error) {
    useAlert(error?.response ? errorOf(error) : error.message);
  } finally {
    isSaving.value = false;
  }
};

const canSave = computed(() => {
  if (editing.value || mode.value === 'text') {
    return form.value.title.trim() && form.value.content.trim();
  }
  if (mode.value === 'url') return form.value.url.trim();
  return Boolean(selectedFile.value);
});

const refresh = async article => {
  busyId.value = article.id;
  try {
    const { data } = await KnowledgeArticlesAPI.refresh(article.id);
    useAlert(
      data.crawling
        ? t('KNOWLEDGE_BASE.SITE_REFRESHING')
        : t('KNOWLEDGE_BASE.REFRESHED')
    );
    await load();
  } catch (error) {
    useAlert(errorOf(error));
  } finally {
    busyId.value = null;
  }
};

const remove = async article => {
  // eslint-disable-next-line no-alert
  if (
    !window.confirm(
      t('KNOWLEDGE_BASE.DELETE_CONFIRM', { title: article.title })
    )
  )
    return;
  busyId.value = article.id;
  try {
    await KnowledgeArticlesAPI.delete(article.id);
    await load();
  } finally {
    busyId.value = null;
  }
};

// Select items (all those the search shows, e.g. every page of a site) to remove at once
const allSelected = computed(
  () =>
    filtered.value.length > 0 &&
    filtered.value.every(article => selectedIds.value.includes(article.id))
);

const toggleAll = () => {
  selectedIds.value = allSelected.value
    ? []
    : filtered.value.map(article => article.id);
};

const toggleOne = id => {
  selectedIds.value = selectedIds.value.includes(id)
    ? selectedIds.value.filter(item => item !== id)
    : [...selectedIds.value, id];
};

// How the list is grouped: by site (pages read from the same site; the rest one by one), or
// every item by agent role, category or the "agrupador" field. Groups start collapsed.
const SITE_PREFIX = 'site:';
const GROUP_BY = ['site', 'role', 'category', 'group'];
const groupBy = ref('site');
const openSites = ref([]);

const isSite = key => key.startsWith(SITE_PREFIX);

// The groups an item goes in (an item for several roles is in each of them)
const groupKeysOf = article => {
  const group = article.group_name || '';
  if (groupBy.value === 'site') return isSite(group) ? [group] : [];
  if (groupBy.value === 'category') return [article.category || ''];
  if (groupBy.value === 'group') return [group];
  if (article.agent_mode === 'assistant') return ['assistant:'];
  return article.agents.length ? article.agents : [''];
};

const groupLabel = key => {
  if (isSite(key)) return key.slice(SITE_PREFIX.length);
  if (key === 'assistant:') return t('KNOWLEDGE_BASE.AGENTS.MODES.assistant');
  if (key) return key;
  if (groupBy.value === 'role') return t('KNOWLEDGE_BASE.AGENTS.ALL');
  return t('KNOWLEDGE_BASE.GROUP_NONE');
};

const siteGroups = computed(() => {
  const groups = {};
  filtered.value.forEach(article => {
    groupKeysOf(article).forEach(key => {
      groups[key] ||= { group: key, url: groupLabel(key), articles: [] };
      groups[key].articles.push(article);
    });
  });
  return Object.values(groups)
    .sort((a, b) => a.url.localeCompare(b.url))
    .map(site => ({
      ...site,
      isSite: isSite(site.group),
      ids: site.articles.map(article => article.id),
    }));
});

const looseArticles = computed(() =>
  groupBy.value === 'site'
    ? filtered.value.filter(article => !isSite(article.group_name || ''))
    : []
);

const toggleOpen = group => {
  openSites.value = openSites.value.includes(group)
    ? openSites.value.filter(item => item !== group)
    : [...openSites.value, group];
};

const toggleSite = site => {
  const allIn = site.ids.every(id => selectedIds.value.includes(id));
  const others = selectedIds.value.filter(id => !site.ids.includes(id));
  selectedIds.value = allIn ? others : [...others, ...site.ids];
};

const deleteIds = async ids => {
  isDeleting.value = true;
  try {
    const { data } = await KnowledgeArticlesAPI.bulkDelete(ids);
    useAlert(t('KNOWLEDGE_BASE.BULK_DELETED', { count: data.deleted }));
    selectedIds.value = selectedIds.value.filter(id => !ids.includes(id));
    await load();
  } catch (error) {
    useAlert(errorOf(error));
  } finally {
    isDeleting.value = false;
  }
};

const removeSite = site => {
  const question = t('KNOWLEDGE_BASE.SITE_DELETE_CONFIRM', {
    url: site.url,
    count: site.ids.length,
  });
  // eslint-disable-next-line no-alert
  if (window.confirm(question)) deleteIds(site.ids);
};

const removeSelected = () => {
  const question = t('KNOWLEDGE_BASE.BULK_DELETE_CONFIRM', {
    count: selectedIds.value.length,
  });
  // eslint-disable-next-line no-alert
  if (window.confirm(question)) deleteIds([...selectedIds.value]);
};

onMounted(load);
</script>

<template>
  <SettingsLayout :is-loading="isLoading" :no-records-found="false">
    <template #header>
      <BaseSettingsHeader
        :title="$t('KNOWLEDGE_BASE.TITLE')"
        :description="$t('KNOWLEDGE_BASE.DESCRIPTION')"
      >
        <template #actions>
          <div class="flex flex-wrap items-center gap-2">
            <HelpTip
              :title="$t('KNOWLEDGE_BASE.AGENTS.HELP_TITLE')"
              :text="$t('KNOWLEDGE_BASE.AGENTS.HELP')"
            />
            <input
              ref="importInput"
              type="file"
              accept=".json"
              class="hidden"
              @change="importFile"
            />
            <Button
              :label="$t('KNOWLEDGE_BASE.IMPORT')"
              icon="i-lucide-file-json"
              :is-loading="isImporting"
              slate
              faded
              sm
              @click="pickImport"
            />
            <Button
              :label="$t('KNOWLEDGE_BASE.NEW_TEXT')"
              icon="i-lucide-file-text"
              sm
              @click="openNew('text')"
            />
            <Button
              :label="$t('KNOWLEDGE_BASE.NEW_FILE')"
              icon="i-lucide-paperclip"
              slate
              faded
              sm
              @click="openNew('file')"
            />
            <Button
              :label="$t('KNOWLEDGE_BASE.NEW_URL')"
              icon="i-lucide-globe"
              slate
              faded
              sm
              @click="openNew('url')"
            />
          </div>
        </template>
      </BaseSettingsHeader>
    </template>
    <template #body>
      <div class="flex flex-col gap-3">
        <p
          class="mb-0 px-3 py-2 rounded-lg bg-n-alpha-2 text-label-small text-n-slate-11"
        >
          {{ $t('KNOWLEDGE_BASE.CANNED_NOTE') }}
        </p>
        <div class="flex flex-wrap items-center gap-2">
          <input
            v-model="search"
            type="search"
            class="!mb-0 flex-1 min-w-[12rem]"
            :placeholder="$t('KNOWLEDGE_BASE.SEARCH')"
          />
          <label
            class="flex items-center gap-2 text-label-small text-n-slate-11"
          >
            {{ $t('KNOWLEDGE_BASE.GROUP_BY') }}
            <select v-model="groupBy" class="!mb-0 !w-auto">
              <option v-for="item in GROUP_BY" :key="item" :value="item">
                {{ $t(`KNOWLEDGE_BASE.GROUP_BY_OPTIONS.${item}`) }}
              </option>
            </select>
          </label>
        </div>
        <div
          v-if="filtered.length"
          class="flex flex-wrap items-center gap-3 px-1 text-label-small text-n-slate-11"
        >
          <label class="flex items-center gap-2 cursor-pointer">
            <Checkbox :model-value="allSelected" @change="toggleAll" />
            {{ $t('KNOWLEDGE_BASE.SELECT_ALL', { count: filtered.length }) }}
          </label>
          <template v-if="selectedIds.length">
            <span>
              {{ $t('KNOWLEDGE_BASE.SELECTED', { count: selectedIds.length }) }}
            </span>
            <Button
              :label="$t('KNOWLEDGE_BASE.DELETE_SELECTED')"
              icon="i-lucide-trash-2"
              ruby
              faded
              xs
              :is-loading="isDeleting"
              @click="removeSelected"
            />
            <Button
              :label="$t('KNOWLEDGE_BASE.CLEAR_SELECTION')"
              slate
              ghost
              xs
              @click="selectedIds = []"
            />
          </template>
        </div>
        <p v-if="!filtered.length" class="m-0 text-body-main text-n-slate-11">
          {{ $t('KNOWLEDGE_BASE.EMPTY') }}
        </p>
        <div
          v-for="site in siteGroups"
          :key="site.group"
          class="flex flex-col gap-2 p-3 rounded-xl outline outline-1 outline-n-weak bg-n-alpha-1"
        >
          <div class="flex items-center gap-3">
            <Checkbox
              :model-value="site.ids.every(id => selectedIds.includes(id))"
              @change="toggleSite(site)"
            />
            <button
              type="button"
              class="flex items-center flex-1 min-w-0 gap-2 text-start"
              @click="toggleOpen(site.group)"
            >
              <span
                class="size-4 shrink-0 text-n-slate-11"
                :class="
                  openSites.includes(site.group)
                    ? 'i-lucide-chevron-down'
                    : 'i-lucide-chevron-right'
                "
              />
              <span
                class="size-4 shrink-0 text-n-slate-11"
                :class="site.isSite ? 'i-lucide-globe' : 'i-lucide-folder'"
              />
              <span class="flex flex-col min-w-0">
                <span
                  class="text-body-main font-medium text-n-slate-12 truncate"
                >
                  {{ site.url }}
                </span>
                <span class="text-label-small text-n-slate-11">
                  {{
                    site.isSite
                      ? $t('KNOWLEDGE_BASE.SITE_GROUP_PAGES', {
                          count: site.articles.length,
                        })
                      : $t('KNOWLEDGE_BASE.GROUP_ITEMS', {
                          count: site.articles.length,
                        })
                  }}
                </span>
              </span>
            </button>
            <div v-if="site.isSite" class="flex gap-1 shrink-0">
              <Button
                v-tooltip.top="$t('KNOWLEDGE_BASE.SITE_REFRESH')"
                icon="i-lucide-refresh-cw"
                :is-loading="busyId === site.articles[0].id"
                slate
                ghost
                xs
                @click="refresh(site.articles[0])"
              />
              <Button
                v-tooltip.top="$t('KNOWLEDGE_BASE.SITE_DELETE')"
                icon="i-lucide-trash-2"
                :is-loading="isDeleting"
                ruby
                ghost
                xs
                @click="removeSite(site)"
              />
            </div>
          </div>
          <template v-if="openSites.includes(site.group)">
            <KnowledgeArticleRow
              v-for="article in site.articles"
              :key="article.id"
              :article="article"
              :selected="selectedIds.includes(article.id)"
              :busy="busyId === article.id"
              @toggle="toggleOne(article.id)"
              @refresh="refresh(article)"
              @edit="openEdit(article)"
              @remove="remove(article)"
            />
          </template>
        </div>
        <KnowledgeArticleRow
          v-for="article in looseArticles"
          :key="article.id"
          :article="article"
          :selected="selectedIds.includes(article.id)"
          :busy="busyId === article.id"
          @toggle="toggleOne(article.id)"
          @refresh="refresh(article)"
          @edit="openEdit(article)"
          @remove="remove(article)"
        />
      </div>

      <Dialog
        ref="dialogRef"
        :title="
          editing
            ? $t('KNOWLEDGE_BASE.EDIT')
            : $t(`KNOWLEDGE_BASE.MODES.${mode}`)
        "
        :confirm-button-label="$t('KNOWLEDGE_BASE.SAVE')"
        :is-loading="isSaving"
        :disable-confirm-button="!canSave"
        width="2xl"
        @confirm="save"
      >
        <div class="flex flex-col gap-3">
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('KNOWLEDGE_BASE.FIELD_TITLE') }}
            <input
              v-model="form.title"
              type="text"
              class="!mb-0"
              :placeholder="
                mode === 'text' || editing
                  ? ''
                  : $t('KNOWLEDGE_BASE.TITLE_OPTIONAL')
              "
            />
          </label>
          <label
            v-if="mode === 'text' || editing"
            class="flex flex-col gap-1 text-label-small text-n-slate-11"
          >
            {{ $t('KNOWLEDGE_BASE.FIELD_CONTENT') }}
            <textarea v-model="form.content" rows="12" class="!mb-0" />
          </label>
          <template v-if="mode === 'text' || editing">
            <p class="mb-0 mt-2 text-label text-n-slate-12">
              {{ $t('KNOWLEDGE_BASE.AGENTS.SECTION') }}
            </p>
            <div class="grid gap-3 sm:grid-cols-3">
              <label
                class="flex flex-col gap-1 text-label-small text-n-slate-11"
              >
                {{ $t('KNOWLEDGE_BASE.AGENTS.MODE') }}
                <select v-model="form.agent_mode" class="!mb-0">
                  <option v-for="item in AGENT_MODES" :key="item" :value="item">
                    {{ $t(`KNOWLEDGE_BASE.AGENTS.MODES.${item}`) }}
                  </option>
                </select>
              </label>
              <label
                class="flex flex-col gap-1 text-label-small text-n-slate-11"
              >
                {{ $t('KNOWLEDGE_BASE.AGENTS.FORMAT') }}
                <select v-model="form.content_format" class="!mb-0">
                  <option v-for="item in FORMATS" :key="item" :value="item">
                    {{ $t(`KNOWLEDGE_BASE.AGENTS.FORMATS.${item}`) }}
                  </option>
                </select>
              </label>
              <label
                class="flex flex-col gap-1 text-label-small text-n-slate-11"
              >
                {{ $t('KNOWLEDGE_BASE.AGENTS.PRIORITY') }}
                <input
                  v-model.number="form.priority"
                  type="number"
                  min="0"
                  max="100"
                  class="!mb-0"
                />
              </label>
            </div>
            <div class="grid gap-3 sm:grid-cols-3">
              <label
                class="flex flex-col gap-1 text-label-small text-n-slate-11"
              >
                {{ $t('KNOWLEDGE_BASE.AGENTS.AGENTS') }}
                <input v-model="form.agents" class="!mb-0" />
                <span>{{ $t('KNOWLEDGE_BASE.AGENTS.AGENTS_HINT') }}</span>
              </label>
              <label
                class="flex flex-col gap-1 text-label-small text-n-slate-11"
              >
                {{ $t('KNOWLEDGE_BASE.AGENTS.CATEGORY') }}
                <input v-model.trim="form.category" class="!mb-0" />
              </label>
              <label
                class="flex flex-col gap-1 text-label-small text-n-slate-11"
              >
                {{ $t('KNOWLEDGE_BASE.AGENTS.GROUP') }}
                <input v-model.trim="form.group_name" class="!mb-0" />
              </label>
            </div>
            <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
              {{ $t('KNOWLEDGE_BASE.AGENTS.KEYWORDS') }}
              <input v-model="form.keywords" class="!mb-0" />
              <span>{{ $t('KNOWLEDGE_BASE.AGENTS.KEYWORDS_HINT') }}</span>
            </label>
            <label
              class="flex items-center gap-2 text-body-main text-n-slate-12"
            >
              <Switch v-model="form.active" />
              {{ $t('KNOWLEDGE_BASE.AGENTS.ACTIVE') }}
            </label>
          </template>
          <label
            v-else-if="mode === 'url'"
            class="flex flex-col gap-1 text-label-small text-n-slate-11"
          >
            {{ $t('KNOWLEDGE_BASE.FIELD_URL') }}
            <input
              v-model="form.url"
              type="url"
              class="!mb-0"
              :placeholder="URL_PLACEHOLDER"
            />
            <span>{{ $t('KNOWLEDGE_BASE.URL_HELP') }}</span>
          </label>
          <template v-if="mode === 'url' && !editing">
            <label
              class="flex items-start gap-2 text-label-small text-n-slate-12"
            >
              <Switch v-model="form.wholeSite" />
              <span class="flex flex-col gap-0.5">
                {{ $t('KNOWLEDGE_BASE.WHOLE_SITE') }}
                <span class="text-n-slate-11">
                  {{ $t('KNOWLEDGE_BASE.WHOLE_SITE_HELP') }}
                </span>
              </span>
            </label>
            <label
              v-if="form.wholeSite"
              class="flex flex-col gap-1 text-label-small text-n-slate-11"
            >
              {{ $t('KNOWLEDGE_BASE.SITE_PAGES', { max: SITE_MAX_PAGES }) }}
              <input
                v-model.number="form.pages"
                type="number"
                min="1"
                :max="SITE_MAX_PAGES"
                class="!mb-0"
              />
            </label>
            <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
              {{ $t('KNOWLEDGE_BASE.AGENTS.MODE') }}
              <select v-model="form.agent_mode" class="!mb-0">
                <option v-for="item in AGENT_MODES" :key="item" :value="item">
                  {{ $t(`KNOWLEDGE_BASE.AGENTS.MODES.${item}`) }}
                </option>
              </select>
            </label>
          </template>
          <label
            v-else
            class="flex flex-col gap-1 text-label-small text-n-slate-11"
          >
            {{ $t('KNOWLEDGE_BASE.FIELD_FILE') }}
            <input
              type="file"
              :accept="ACCEPTED_FILES"
              class="!mb-0"
              @change="onFile"
            />
            <span>{{ $t('KNOWLEDGE_BASE.FILE_HELP') }}</span>
          </label>
        </div>
      </Dialog>
    </template>
  </SettingsLayout>
</template>
