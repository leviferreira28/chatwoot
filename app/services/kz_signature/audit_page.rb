# The audit page joined after a signed contract: the document and its SHA-256 before
# signing, who signed and with which WhatsApp, every step with its time, IP and device, the
# signature itself and how the file is sealed. Written as HTML for kzsign to turn into PDF
# with LibreOffice, which reads table borders and widths from attributes, not CSS; every
# value is escaped.
class KzSignature::AuditPage
  include ERB::Util

  TIME_ZONE = 'America/Bahia'.freeze
  TABLE = '<table border="1" cellpadding="4" cellspacing="0" width="100%">'.freeze

  pattr_initialize :request, :setting, [{ timestamp: true }]

  def html
    <<~HTML
      <html><head><meta charset="utf-8"><style>#{style}</style></head><body>
      <h1>#{t('title')}</h1>
      #{summary}
      <h2>#{t('steps')}</h2>
      #{steps}
      <h2>#{t('signature')}</h2>
      #{signature}
      <h2>#{t('seal')}</h2>
      <p>#{h(t(timestamp ? 'seal_text' : 'seal_text_no_timestamp', subject: setting.certificate_subject.to_s,
                                                                   issuer: setting.certificate_issuer.to_s))}</p>
      <p class="small">#{h(t('legal'))}</p>
      </body></html>
    HTML
  end

  private

  def t(key, **values)
    I18n.t("kz_signature.audit.#{key}", **values)
  end

  def style
    'body,h1,h2,p,td,th{font-family:"DejaVu Sans",sans-serif}body{font-size:9pt;color:#111}h1{font-size:14pt}h2{font-size:11pt}' \
      'td,th{font-size:8pt;text-align:left;vertical-align:top}.small{font-size:7.5pt;color:#444}'
  end

  def summary
    rows = document_rows.merge(signer_rows).compact_blank
    "#{TABLE}#{rows.map { |label, value| "<tr><th width=\"30%\">#{h(label)}</th><td>#{h(value)}</td></tr>" }.join}</table>"
  end

  def document_rows
    { t('document') => request.name, t('protocol') => "KZS-#{request.id}", t('original_hash') => request.original_sha256 }
  end

  def signer_rows
    { t('signer') => request.signer_name, t('document_number') => document_number, t('whatsapp') => request.signer_phone,
      t('sent_by') => request.sent_by, t('signed_at') => local(request.signed_at) }
  end

  def steps
    rows = request.events.map do |event|
      "<tr><td>#{h(local(event['at']))}</td><td>#{h(t("events.#{event['event']}", default: event['event']))}</td>" \
        "<td>#{h(event['ip'])}</td><td>#{h(event['user_agent'].to_s.first(120))}</td></tr>"
    end
    "#{TABLE}<tr><th>#{t('when')}</th><th>#{t('what')}</th><th>IP</th><th>#{t('device')}</th></tr>#{rows.join}</table>"
  end

  def signature
    typed = request.events.reverse.find { |event| event['event'] == 'signed' }.to_h['typed_name']
    return "<p>#{h(t('typed', name: typed))}</p>" if typed.present?
    return '' unless request.signature_image.attached?

    "<img src=\"data:image/png;base64,#{Base64.strict_encode64(request.signature_image.download)}\">"
  end

  def document_number
    request.answers.find { |answer| answer['variable'].to_s.include?('cpf_cnpj') }.to_h['value']
  end

  def local(time)
    return if time.blank?

    Time.zone.parse(time.to_s).in_time_zone(TIME_ZONE).strftime('%d/%m/%Y %H:%M:%S (UTC%:z)')
  end
end
