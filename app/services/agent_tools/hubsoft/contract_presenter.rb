# One HubSoft service as the AI agents see a contract: status, plan, address, connection and
# packages. The PPPoE password is never read; the equipment serial stays internal.
class AgentTools::Hubsoft::ContractPresenter
  pattr_initialize :service, :setting

  def perform
    plan.merge(connection).merge(
      'contrato_id' => service['id_cliente_servico'].to_s, 'contrato_status' => service['status'],
      'contrato_status_prefixo' => service['status_prefixo'], 'endereco_instalacao' => address_text,
      'cep_instalacao' => address['cep'], 'coordenadas_instalacao' => coordinates, 'pppoe_login' => service['login'],
      'serial_equipamento' => service['phy_addr'].presence, 'pacotes' => packages, 'possui_kzplay' => kzplay?, 'alerta' => alert
    )
  end

  def alert
    return unless service['alerta']

    Array.wrap(service['alerta_mensagens']).map(&:to_s).compact_blank.join(' • ').presence
  end

  private

  def plan
    { 'plano_id_contratado' => service['id_servico'].to_s, 'plano_contratado' => service['nome'],
      'plano_download' => service['velocidade_download'], 'plano_upload' => service['velocidade_upload'] }
  end

  def connection
    last = service['ultima_conexao'].is_a?(Hash) ? service['ultima_conexao'] : {}
    { 'status_conexao' => last['conectado'] ? 'online' : 'offline', 'status_conexao_resumido' => last['status_txt_resumido'],
      'data_conexao' => last['ultima_conexao_datetime'], 'data_desconexao' => last['ultima_desconexao_datetime'] }
  end

  def address
    found = Array.wrap(service['endereco_instalacao']).first
    found.is_a?(Hash) ? found : {}
  end

  # "Rua A 161, Centro, Serrinha, BA"
  def address_text
    street = [address['endereco'], address['numero']].compact_blank.join(' ')
    [street, address['bairro'], address['cidade'], address['uf']].compact_blank.join(', ').presence
  end

  def coordinates
    latitude = address.dig('coordenadas', 'latitude')
    longitude = address.dig('coordenadas', 'longitude')
    "#{latitude},#{longitude}" if latitude.present? && longitude.present?
  end

  def packages
    Array(service['pacotes']).map do |package|
      data = package['pacote'].is_a?(Hash) ? package['pacote'] : package
      data['descricao'].presence || data['nome']
    end.compact_blank
  end

  def kzplay?
    names = packages.map(&:downcase)
    setting.kzplay_terms.any? { |term| names.any? { |name| name.include?(term) } }
  end
end
