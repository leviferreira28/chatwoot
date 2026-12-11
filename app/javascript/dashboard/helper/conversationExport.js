import MessageAPI from 'dashboard/api/inbox/message';

// Conversation export to PDF: the whole history goes into a printable page and the
// browser's print dialog saves it as PDF ("Salvar como PDF").
const MAX_PAGES = 200;
const MESSAGE_TYPES = { INCOMING: 0, OUTGOING: 1, ACTIVITY: 2, TEMPLATE: 3 };

const escapeHtml = value =>
  String(value ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');

const formatTime = seconds =>
  new Date(seconds * 1000).toLocaleString([], {
    day: '2-digit',
    month: '2-digit',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
  });

const authorOf = (message, contactName, labels) => {
  if (message.message_type === MESSAGE_TYPES.INCOMING) return contactName;
  if (message.private)
    return `${message.sender?.name || labels.agent} (${labels.note})`;
  return message.sender?.name || labels.agent;
};

const attachmentsOf = message =>
  (message.attachments || [])
    .map(
      attachment =>
        `<div class="file">📎 <a href="${escapeHtml(attachment.data_url)}">${escapeHtml(
          attachment.file_type
        )}</a>${
          attachment.transcribed_text
            ? `<div class="transcript">${escapeHtml(attachment.transcribed_text)}</div>`
            : ''
        }</div>`
    )
    .join('');

export const buildConversationHtml = ({
  title,
  subtitle,
  contactName,
  messages,
  labels,
}) => {
  const rows = messages
    .map(message => {
      if (message.message_type === MESSAGE_TYPES.ACTIVITY) {
        return `<div class="activity">${escapeHtml(message.content)} · ${formatTime(message.created_at)}</div>`;
      }
      const side =
        message.message_type === MESSAGE_TYPES.INCOMING ? 'in' : 'out';
      const note = message.private ? ' note' : '';
      return `<div class="msg ${side}${note}"><div class="meta">${escapeHtml(
        authorOf(message, contactName, labels)
      )} · ${formatTime(message.created_at)}</div><div class="text">${escapeHtml(
        message.content
      )}</div>${attachmentsOf(message)}</div>`;
    })
    .join('');

  return `<!DOCTYPE html><html><head><meta charset="utf-8"><title>${escapeHtml(title)}</title><style>
body{font-family:system-ui,sans-serif;color:#1c2024;margin:24px;font-size:12px}
h1{font-size:16px;margin:0 0 4px}p.sub{color:#60646c;margin:0 0 16px}
.msg{max-width:75%;margin:6px 0;padding:8px 10px;border-radius:10px;break-inside:avoid}
.in{background:#f0f0f3}.out{background:#dcf4e5;margin-left:auto}.note{background:#fff4d5}
.meta{color:#60646c;font-size:10px;margin-bottom:2px}.text{white-space:pre-wrap;word-break:break-word}
.activity{text-align:center;color:#80838d;font-size:10px;margin:8px 0}
.file{margin-top:4px}.transcript{font-style:italic;color:#60646c}
</style></head><body><h1>${escapeHtml(title)}</h1><p class="sub">${escapeHtml(subtitle)}</p>${rows}</body></html>`;
};

// Pages back from the newest message until the start of the conversation
const loadAllMessages = async (conversationId, before, page = 0) => {
  if (page >= MAX_PAGES) return [];
  const { data } = await MessageAPI.getPreviousMessages({
    conversationId,
    before,
  });
  const batch = data.payload || [];
  if (!batch.length) return [];
  const older = await loadAllMessages(conversationId, batch[0].id, page + 1);
  return [...older, ...batch];
};

// A hidden frame prints without being blocked as a popup
const printHtml = html => {
  const frame = document.createElement('iframe');
  frame.style.position = 'fixed';
  frame.style.width = '0';
  frame.style.height = '0';
  frame.style.border = '0';
  document.body.appendChild(frame);
  frame.contentDocument.open();
  frame.contentDocument.write(html);
  frame.contentDocument.close();
  frame.contentWindow.focus();
  frame.contentWindow.print();
  setTimeout(() => frame.remove(), 1000);
};

export const exportConversationPdf = async ({
  conversationId,
  title,
  subtitle,
  contactName,
  labels,
}) => {
  const messages = await loadAllMessages(conversationId);
  printHtml(
    buildConversationHtml({ title, subtitle, contactName, messages, labels })
  );
};
