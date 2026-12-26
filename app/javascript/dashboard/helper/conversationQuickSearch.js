// The search box above the conversation list: by the contact's name or number, among the
// conversations already in the list. Digits are compared without formatting, so
// "75 99251-1474" finds "+5575992511474".
export const matchesQuickSearch = (conversation, term) => {
  const text = String(term || '')
    .trim()
    .toLowerCase();
  if (!text) return true;
  const sender = conversation?.meta?.sender || {};
  if (
    String(sender.name || '')
      .toLowerCase()
      .includes(text)
  )
    return true;
  const digits = text.replace(/\D/g, '');
  return (
    digits.length >= 3 &&
    String(sender.phone_number || '')
      .replace(/\D/g, '')
      .includes(digits)
  );
};
