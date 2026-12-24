# The signatures report joined after a signed contract, one page in the layout of the
# reports people know from other signing platforms: the document (status, protocol, the SHA-256
# before signing) with the QR Code of the ITI validator and its access code, a card for the
# signer (signature picture, when, the codes confirmed, location, IP, device), the history of
# steps and the ICP-Brasil seal. Written as HTML for kzsign to turn into PDF with LibreOffice,
# which reads table layout from attributes (no nested tables); kzsign puts in the pictures
# named kzsign:logo and kzsign:qr. Every value is escaped.
class KzSignature::AuditPage
  include ERB::Util

  TIME_ZONE = 'America/Bahia'.freeze
  GREEN = '#025F01'.freeze
  CARD = '<table width="100%" border="1" cellpadding="6" cellspacing="0" bordercolor="#D1D5DB">'.freeze
  ROW = '<table width="100%" cellpadding="1" cellspacing="0">'.freeze

  pattr_initialize :request, :setting, [{ timestamp: true }]

  def html
    <<~HTML
      <html><head><meta charset="utf-8"><style>#{style}</style></head><body>
      #{header}<hr>
      #{document_block}<hr>
      #{ROW}<tr><td><p class="h">#{t('signatures')}</p></td><td align="right"><p class="m">#{t('count', count: 1)}</p></td></tr></table>
      #{signer_card}
      <p class="h">#{t('history')}</p>
      <p class="s">#{history}</p>
      #{seal}
      </body></html>
    HTML
  end

  private

  def t(key, **values)
    I18n.t("kz_signature.audit.#{key}", **values)
  end

  def style
    'body,p,td,th,span{font-family:"DejaVu Sans",sans-serif}body{font-size:8pt;color:#1F2937}' \
      '.t{font-size:15pt;font-weight:bold;color:#111}.m{color:#555;font-size:7.5pt}.k{font-weight:bold}' \
      ".n{font-size:11pt;font-weight:bold;letter-spacing:1px}.b{color:#{GREEN};font-weight:bold;font-size:7.5pt}" \
      '.s{font-size:7pt;color:#555}.h{font-size:10pt;font-weight:bold}'
  end

  def header
    "#{ROW}<tr><td width=\"60%\"><p class=\"t\">#{h(t('title'))}</p>" \
      "<p class=\"m\">#{h(t('time_zone'))}<br>#{h(t('generated_at', at: local(Time.current)))}</p></td>" \
      '<td width="40%" align="right"><img src="kzsign:logo" width="170"></td></tr></table>'
  end

  def document_block
    "#{ROW}<tr><td width=\"80%\" valign=\"top\"><p>#{document_lines.join('<br>')}</p></td>" \
      "<td width=\"20%\" align=\"center\" valign=\"top\"><img src=\"kzsign:qr\" width=\"90\"><br>" \
      "<span class=\"s\">#{h(t('access_code'))}<br><b>#{h(request.access_code)}</b></span></td></tr></table>"
  end

  def document_lines
    rows = { t('status') => t('signed_status'), t('document') => request.name, t('protocol') => "KZS-#{request.id}",
             t('created_at') => local(request.created_at), t('document_number') => document_number }.compact_blank
    rows.map { |label, value| "<span class=\"k\">#{h(label)}:</span> #{h(value)}" } +
      ["<span class=\"k\">#{h(t('original_hash'))}:</span><br>#{h(request.original_sha256)}"]
  end

  def signer_card
    "#{CARD}<tr><td width=\"75%\" valign=\"top\"><p><span class=\"b\">&#10004; #{h(t('signed_badge'))}</span>&nbsp;&nbsp;" \
      "<span class=\"b\">#{h(t('via'))}</span></p><p class=\"n\">#{h(request.signer_name.to_s.upcase)}</p>" \
      "<p class=\"s\">#{h(t('signed_at', at: local(request.signed_at)))}<br>#{h(signature_kind)}</p></td>" \
      "<td width=\"25%\" align=\"center\" valign=\"top\"><p class=\"s\">#{h(t('signature'))}</p>#{signature_picture}" \
      "<p class=\"s\">#{h(request.signer_name)}</p></td></tr>" \
      "<tr><td colspan=\"2\" valign=\"top\"><p class=\"k\">#{h(t('authentication'))}</p><p class=\"s\">#{authentication}</p></td></tr></table>"
  end

  def authentication
    (code_lines + device_lines).map { |line| h(line) }.join('<br>')
  end

  def code_lines
    [(t('whatsapp_confirmed', phone: request.signer_phone) if request.otp_verified_at),
     (t('email_confirmed', email: request.signer_email) if request.email_otp_verified_at)].compact
  end

  def device_lines
    location = signed_event['location']
    [(t('location', **location.symbolize_keys.slice(:latitude, :longitude, :accuracy)) if location),
     ("IP: #{signed_event['ip']}" if signed_event['ip']),
     (t('device', device: signed_event['user_agent']) if signed_event['user_agent'])].compact
  end

  def history
    request.events.filter_map do |event|
      next if event['event'] == 'consent'

      line = "#{local(event['at'])} · #{t("events.#{event['event']}", default: event['event'])}"
      line += " #{t('by', name: event['by'])}" if event['event'] == 'created' && event['by'].present?
      line += " · IP #{event['ip']}" if event['ip'].present?
      h(line)
    end.join('<br>')
  end

  def seal
    text = t(timestamp ? 'seal_text' : 'seal_text_no_timestamp', subject: setting.certificate_subject.to_s, issuer: setting.certificate_issuer.to_s)
    "<table width=\"100%\" border=\"1\" cellpadding=\"6\" cellspacing=\"0\" bordercolor=\"#{GREEN}\"><tr><td>" \
      "<p class=\"b\">#{h(t('seal'))}</p><p class=\"s\">#{h(text)}</p><p class=\"s\">#{h(t('legal'))}</p></td></tr></table>"
  end

  def signed_event
    @signed_event ||= request.events.reverse.find { |event| event['event'] == 'signed' }.to_h
  end

  def signature_kind
    typed = signed_event['typed_name']
    typed.present? ? t('typed', name: typed) : t('drawn')
  end

  def signature_picture
    return "<p>#{h(signed_event['typed_name'])}</p>" unless request.signature_image.attached?

    "<p><img src=\"data:image/png;base64,#{Base64.strict_encode64(request.signature_image.blob.open(&:read))}\" height=\"45\"></p>"
  end

  def document_number
    request.answers.find { |answer| answer['variable'].to_s.include?('cpf_cnpj') }.to_h['value']
  end

  def local(time)
    return if time.blank?

    Time.zone.parse(time.to_s).in_time_zone(TIME_ZONE).strftime('%d/%m/%Y %H:%M:%S')
  end
end
