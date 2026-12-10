import { ref } from 'vue';
import { readRecentPages, rememberPage } from 'dashboard/helper/painel';

// Pages the user opened lately, shown on the home page. Kept in this browser only.
const recentPages = ref(readRecentPages(window.localStorage));

// Conversation pages change all the time and the home page is where they are listed
const SKIPPED_ROUTES = ['kz_home', 'inbox_conversation'];

export function useRecentPages() {
  const trackRoute = route => {
    if (!route.name || SKIPPED_ROUTES.includes(route.name)) return;
    recentPages.value = rememberPage(window.localStorage, {
      name: String(route.name),
      path: route.path,
    });
  };

  return { recentPages, trackRoute };
}
