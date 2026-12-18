# Picks, from a customer's unpaid HubSoft invoices, the ones the agent offers: for each
# service, every overdue invoice (oldest first) or, with none overdue, only the next one to
# fall due. Paid and cancelled ones are left out. Numbered in one sequence across services,
# so the customer answers with one number.
class AgentTools::Hubsoft::InvoiceSelection
  CLOSED_STATUSES = %w[pago paga quitado quitada cancelado cancelada].freeze
  PAID_FLAGS = [true, 'true'].freeze
  TIME_ZONE = 'America/Bahia'.freeze

  pattr_initialize :invoices

  def perform
    number = 0
    groups.filter_map do |_key, items|
      chosen = pick(items)
      next if chosen.empty?

      chosen.map { |item| present(item, number += 1) }
    end.flatten
  end

  private

  def today
    @today ||= Time.find_zone(TIME_ZONE).today
  end

  def groups
    open_invoices.group_by { |item| service_key(item[:raw]) }
  end

  def open_invoices
    invoices.filter_map do |invoice|
      next if PAID_FLAGS.include?(invoice['quitado']) || CLOSED_STATUSES.include?(invoice['status'].to_s.strip.downcase)

      due = parse_date(invoice['data_vencimento'])
      { raw: invoice, due: due } if due
    end
  end

  def pick(items)
    overdue = items.select { |item| item[:due] < today }.sort_by { |item| item[:due] }
    overdue.presence || items.select { |item| item[:due] >= today }.min_by { |item| item[:due] }.then { |item| Array.wrap(item) }
  end

  def present(item, number)
    invoice = item[:raw]
    service = invoice.dig('cliente', 'servico') || invoice['servico'] || {}
    {
      'numero' => number, 'id_fatura' => invoice['id_fatura'].to_s, 'id_servico' => service_key(invoice),
      'nome_servico' => service['nome'], 'endereco_instalacao' => address(service['endereco_instalacao']),
      'nome_razaosocial' => invoice.dig('cliente', 'nome_razaosocial'), 'vencimento' => item[:due].strftime('%d/%m/%Y'),
      'dias_vencido' => [(today - item[:due]).to_i, 0].max, 'status' => invoice['status']
    }.merge(payment(invoice))
  end

  # Kept in the conversation state for sending; the model never gets the code or the link
  def payment(invoice)
    {
      'valor' => format('%.2f', amount(invoice)), 'link' => invoice['link'].presence || invoice['link_pagamento'],
      'pix_copia_cola' => invoice['pix_copia_cola'].presence, 'linha_digitavel' => invoice['linha_digitavel'].to_s.gsub(/\D/, '').presence
    }
  end

  def service_key(invoice)
    service = invoice.dig('cliente', 'servico') || invoice['servico'] || {}
    (service['id_cliente_servico'] || invoice['id_cliente_servico'] || invoice['contrato_id']).to_s.presence ||
      invoice.dig('cliente', 'codigo_cliente').to_s
  end

  def address(value)
    return value if value.is_a?(String)
    return if value.blank?

    value['completo'].presence || value.values_at('endereco', 'numero', 'bairro', 'cidade', 'uf').compact_blank.join(', ')
  end

  # HubSoft sends "1.234,56" or 1234.56
  def amount(invoice)
    value = invoice['valor_corrigido'].presence || invoice['valor']
    return value.to_f if value.is_a?(Numeric)

    text = value.to_s.strip
    text = text.delete('.').tr(',', '.') if text.include?(',')
    text.to_f
  end

  def parse_date(value)
    text = value.to_s.split(/[T ]/).first.to_s
    return Date.strptime(text, '%d/%m/%Y') if text.match?(%r{\A\d{2}/\d{2}/\d{4}\z})

    Date.iso8601(text) if text.match?(/\A\d{4}-\d{2}-\d{2}\z/)
  rescue Date::Error
    nil
  end
end
