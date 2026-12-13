# HubSoft lookups of the conversation side tabs: the connection log of a service login
# (Suporte), the payment receipts of a customer (Financeiro) and whether an address or a
# location has coverage (Lead). Read only; available to every agent of the account.
class Api::V1::Accounts::HubsoftReportsController < Api::V1::Accounts::BaseController
  # The tab shows 10 sessions at a time, with "Mostrar mais" for the rest
  CONNECTION_LIMIT = 100
  RECEIPT_LIMIT = 20
  RECEIPT_PERIOD = 180.days
  VIABILITY_RADIUS_METERS = 250
  VIABILITY_BOX_LIMIT = 5
  ADDRESS_FIELDS = %i[endereco numero bairro cidade estado].freeze

  before_action :fetch_setting

  def connection_log
    response = client.get('cliente/extrato_conexao', busca: 'login', termo_busca: params.require(:login), limit: CONNECTION_LIMIT)
    render json: {
      payload: Array(response['registros']).map { |record| present_connection(record) },
      totals: present_connection_totals(response['estatisticas'] || {})
    }
  rescue Hubsoft::Client::EmptyResult
    render json: { payload: [], totals: nil }
  end

  def receipts
    response = client.get('financeiro/recibo', busca: 'id_cliente', termo_busca: params.require(:customer_id).to_i, tipo_data: 'data_pagamento',
                                               data_inicio: RECEIPT_PERIOD.ago.to_date.iso8601, data_fim: Date.current.iso8601,
                                               itens_por_pagina: RECEIPT_LIMIT)
    receipts = Array(response['recibos']).sort_by { |receipt| receipt['data_pagamento'].to_s }.reverse
    render json: { payload: receipts.map { |receipt| present_receipt(receipt) } }
  rescue Hubsoft::Client::EmptyResult
    render json: { payload: [] }
  end

  def viability
    response = client.post('mapeamento/viabilidade/consultar', viability_query)
    boxes = Array(response.dig('resultado', 'projetos')).flat_map { |project| Array(project.dig('busca', 'elementos', 'data')) }
    boxes = boxes.map { |box| present_box(box) }.sort_by { |box| box[:distance_meters] }
    render json: { viable: boxes.any? { |box| box[:available].positive? }, boxes: boxes.first(VIABILITY_BOX_LIMIT) }
  rescue Hubsoft::Client::EmptyResult
    render json: { viable: false, boxes: [] }
  end

  rescue_from Hubsoft::Client::Error do |error|
    render_could_not_create_error(error.message)
  end

  private

  def fetch_setting
    @setting = Current.account.hubsoft_setting
    render_could_not_create_error(I18n.t('hubsoft.errors.not_configured')) unless @setting&.enabled?
  end

  def client
    @client ||= Hubsoft::Client.new(@setting)
  end

  # Coordinates when the agent has the customer's location, otherwise the typed address
  def viability_query
    query = { raio: VIABILITY_RADIUS_METERS, detalhar_portas: false }
    if params[:latitude].present? && params[:longitude].present?
      return query.merge(tipo_busca: 'coordenadas', latitude: params[:latitude].to_f, longitude: params[:longitude].to_f)
    end

    address = params.require(:address).permit(*ADDRESS_FIELDS)
    missing = ADDRESS_FIELDS.reject { |field| address[field].present? }
    raise Hubsoft::Client::Error, I18n.t('hubsoft.errors.viability_address') if missing.any?

    query.merge(tipo_busca: 'endereco', endereco: address.to_h)
  end

  def present_connection(record)
    {
      started_at: record['acctstarttimebr'], stopped_at: record['acctstoptimebr'], ip: record['framedipaddress'], mac: record['callingstationid'],
      download_mb: record['download_megabytes'], upload_mb: record['upload_megabytes']
    }
  end

  def present_connection_totals(stats)
    { connections: stats['total_conexoes'], download_mb: stats['download_total'], upload_mb: stats['upload_total'] }
  end

  def present_receipt(receipt)
    {
      id: receipt['id_recibo'], number: receipt['numero_recibo'], amount: receipt['valor'], paid_on: receipt['data_pagamento'],
      methods: Array(receipt['meios_pagamento']).pluck('descricao').compact.uniq,
      charges: Array(receipt['cobrancas']).map { |charge| present_charge(charge) }
    }
  end

  def present_charge(charge)
    { description: charge['descricao'], due_date: charge['data_vencimento'], amount: charge['valor_recebido'] }
  end

  def present_box(box)
    { name: box['caixa'], distance: box['distancia'], distance_meters: box['distancia'].to_f, available: box['disponiveis'].to_i }
  end
end
