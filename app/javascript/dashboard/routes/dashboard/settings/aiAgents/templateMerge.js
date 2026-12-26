// The texts of "Atualizar pelo modelo" from the sections merged by the server
// (AiAgents::TemplateMerge) and the choice made for each one.
export const MERGED_FIELDS = ['prompt', 'internal_base', 'handoff_description'];

const chosen = entry => (entry.choice === 'mine' ? entry.mine : entry.theirs);

// The sections in order, each without its trailing blank lines, one blank line between them
export const composeText = entries => {
  const parts = entries
    .map(entry => chosen(entry).replace(/\s+$/, ''))
    .filter(text => text.trim());
  return parts.length ? `${parts.join('\n\n')}\n` : '';
};

export const composeHandoff = entries => chosen(entries[0] || {}).trim();

// { auto, mine, conflict, same } of all the texts
export const countStatuses = merge =>
  MERGED_FIELDS.flatMap(field => merge[field] || []).reduce(
    (counts, entry) => ({
      ...counts,
      [entry.status]: counts[entry.status] + 1,
    }),
    { auto: 0, mine: 0, conflict: 0, same: 0 }
  );
