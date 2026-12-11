// Conversations started from a Click-to-WhatsApp ad (marked by the backend from the
// customer's first message). Meta gives 72 hours from it to send templates for free.
export const AD_FREE_WINDOW_HOURS = 72;

export const adReferral = conversation =>
  conversation?.additional_attributes?.ad_referral || null;

export const adFreeWindowEnd = referral =>
  referral?.at
    ? new Date((referral.at + AD_FREE_WINDOW_HOURS * 3600) * 1000)
    : null;
