# The signatures report joined after a signed contract, one page in the layout of the
# reports people know from other signing platforms: the document (status, protocol, the SHA-256
# before signing) with the QR Code of the ITI validator and its access code, a card for the
# signer (signature picture, when, the codes confirmed, location, IP, device), the history of
# steps, the document and selfie photos marked CONFIDENCIAL (when asked), the ICP-Brasil seal
# and the integrity lines. Written as HTML for kzsign to turn into PDF with LibreOffice,
# which reads table layout and type from attributes and tags (<b>, <font>), not reliably from
# CSS classes, and takes no nested tables; kzsign puts in the pictures
# named kzsign:logo and kzsign:qr. Every value is escaped.
class KzSignature::AuditPage
  include ERB::Util

  TIME_ZONE = 'America/Bahia'.freeze
  GREEN = '#025F01'.freeze
  CARD = '<table width="100%" border="1" cellpadding="6" cellspacing="0" bordercolor="#D1D5DB">'.freeze
  ROW = '<table width="100%" cellpadding="1" cellspacing="0">'.freeze

  # photos: { kind => { image:, at: } } already marked (KzSignature::Photos#marked)
  pattr_initialize :request, :setting, [{ timestamp: true, photos: {} }]

  def html
    <<~HTML
      <html><head><meta charset="utf-8"><style>#{style}</style></head><body>
      #{header}<hr>
      #{document_block}<hr>
      #{ROW}<tr><td>#{heading(t('signatures'))}</td><td align="right"><p class="m">#{t('count', count: 1)}</p></td></tr></table>
      #{signer_card}
      #{heading(t('history'))}
      <p class="s">#{history}</p>
      #{attachments}
      #{seal}
      #{integrity}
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

  def heading(text)
    "<p class=\"h\"><font size=\"3\"><b>#{h(text)}</b></font></p>"
  end

  def green(text)
    "<font color=\"#{GREEN}\"><b>#{h(text)}</b></font>"
  end

  def header
    "#{ROW}<tr><td width=\"60%\"><p class=\"t\"><font size=\"5\"><b>#{h(t('title'))}</b></font></p>" \
      "<p class=\"m\">#{h(t('time_zone'))}<br>#{h(t('generated_at', at: local(Time.current)))}</p></td>" \
      '<td width="40%" align="right"><img src="kzsign:logo" width="170"></td></tr></table>'
  end

  def document_block
    "#{ROW}<tr><td width=\"80%\" valign=\"top\"><p>#{document_lines.join('<br>')}</p></td>" \
      '<td width="20%" align="center" valign="top"><img src="kzsign:qr" width="90"><br>' \
      "<span class=\"s\">#{h(t('access_code'))}<br><b>#{h(request.access_code)}</b></span></td></tr></table>"
  end

  def document_lines
    rows = { t('status') => t('signed_status'), t('document') => request.name, t('protocol') => "KZS-#{request.id}",
             t('created_at') => local(request.created_at), t('document_number') => document_number }.compact_blank
    rows.map { |label, value| "<b>#{h(label)}:</b> #{h(value)}" } +
      ["<b>#{h(t('original_hash'))}:</b><br>#{h(request.original_sha256)}"]
  end

  def signer_card
    "#{CARD}<tr><td width=\"75%\" valign=\"top\"><p>#{green("\u2714 #{t('signed_badge')}")}&nbsp;&nbsp;#{green(t('via'))}</p>" \
      "<p class=\"n\"><font size=\"3\"><b>#{h(request.signer_name.to_s.upcase)}</b></font></p>" \
      "<p class=\"s\">#{h(t('signed_at', at: local(request.signed_at)))}<br>#{h(signature_kind)}</p></td>" \
      "<td width=\"25%\" align=\"center\" valign=\"top\"><p class=\"s\">#{h(t('signature'))}</p>#{signature_picture}" \
      "<p class=\"s\">#{h(request.signer_name)}</p></td></tr>" \
      "<tr><td colspan=\"2\" valign=\"top\"><p><b>#{h(t('authentication'))}</b></p><p class=\"s\">#{authentication}</p></td></tr></table>"
  end

  # The document and selfie photos, marked CONFIDENCIAL with when they were sent, two per row
  def attachments
    return '' if photos.empty?

    rows = photos.map { |kind, photo| attachment_cell(kind, photo) }.each_slice(2).map do |pair|
      "<tr>#{pair.join}#{'<td width="50%"></td>' if pair.size == 1}</tr>"
    end
    "#{heading(t('attachments'))}#{CARD}#{rows.join}</table>"
  end

  def attachment_cell(kind, photo)
    sent = photo[:at] && t('photo_sent_at', at: photo[:at].strftime('%d/%m/%Y %H:%M:%S'))
    "<td width=\"50%\" align=\"center\" valign=\"top\"><p class=\"s\"><b>#{h(photo_label(kind))}</b><br>" \
      "#{h(request.signer_name.to_s.upcase)}<br>#{h(sent)}</p>" \
      "<p><img src=\"data:image/jpeg;base64,#{Base64.strict_encode64(photo[:image])}\" height=\"200\"></p></td>"
  end

  # A document of one side shows by its name (CNH, RG novo, CNH digital)
  def photo_label(kind)
    type = request.document_type
    return t("document_#{type}") if kind == 'document_front' && %w[cnh cin digital].include?(type)

    t("photo_#{kind}")
  end

  # The closing lines: the ICP-Brasil integrity and where to check it
  def integrity
    "<hr><p>#{green(t('integrity'))}</p><p class=\"s\">#{h(t('integrity_text'))}<br>#{h(t('integrity_check'))}</p>" \
      "<p class=\"s\">#{h(t('report_part', protocol: "KZS-#{request.id}", contract: request.name))}</p>"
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
      "<p>#{green(t('seal'))}</p><p class=\"s\">#{h(text)}</p><p class=\"s\">#{h(t('legal'))}</p></td></tr></table>"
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
