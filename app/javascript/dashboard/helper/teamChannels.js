// "Canais do time": a team serves the channels in its inbox_ids, and only its members see them

export const teamsServingInbox = (teams, inboxId) =>
  teams.filter(team => (team.inbox_ids || []).includes(Number(inboxId)));

// For several conversations at once: the teams that serve every one of their channels
export const teamsServingAllInboxes = (teams, inboxIds) =>
  teams.filter(team =>
    inboxIds.every(inboxId => (team.inbox_ids || []).includes(Number(inboxId)))
  );

// The choices of a transfer: the channel's teams, plus the conversation's current team
export const transferTeams = (teams, inboxId, currentTeamId) =>
  teams.filter(
    team =>
      team.id === currentTeamId ||
      (team.inbox_ids || []).includes(Number(inboxId))
  );
