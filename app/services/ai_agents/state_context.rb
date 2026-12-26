# The customer and the contract of the conversation as the AI reads them in the technical
# context, every turn: the results of the HubSoft tools stay only in the turn that called
# them, so a choice the customer answers in the next message ("1") still finds its ids here.
# While nothing is chosen, it lists the options in the order the customer saw them. The chosen
# record also carries the registration data a new installation reuses (RG, birth date, mother's
# name, e-mail), so the agent doesn't ask for them again a few turns later.
class AiAgents::StateContext
  pattr_initialize :state

  def customer
    chosen = state.invoice_customer
    return chosen_line(chosen) if chosen
    return 'não identificado' if state.customers.empty?

    "ainda não escolhido. Cadastros deste telefone, na ordem mostrada ao cliente: #{numbered(state.customers) { |item| customer_line(item) }}"
  end

  def contract
    selected = state.selected_contract
    return selected_line(selected) if selected

    contracts = Array(state.invoice_customer&.dig('contratos'))
    return 'nenhum' if contracts.empty?

    "ainda não escolhido. Contratos do cadastro, na ordem mostrada ao cliente: #{numbered(contracts) { |item| contract_line(item) }}"
  end

  private

  def numbered(items, &)
    items.each_with_index.map { |item, index| "#{index + 1}) #{yield(item)}" }.join('; ')
  end

  def chosen_line(customer)
    registration = customer['dados_cadastro']
    # As in the search's answer: one record found (or searched by the whole CPF/CNPJ), never one
    # picked among several on a phone
    return customer_line(customer) if registration.blank? || !state.customers.one?

    "#{customer_line(customer)} — dados_cadastro: #{registration.to_json}"
  end

  def customer_line(customer)
    "cliente_id #{customer['cliente_id']} — #{customer['nome_cliente']} — CPF/CNPJ final #{customer['cpf_cnpj'].to_s.last(4)}"
  end

  # The chosen contract also carries the plan's speeds, which a later turn may be asked about
  def selected_line(contract)
    speeds = contract.values_at('plano_download', 'plano_upload')
    return contract_line(contract) if speeds.all?(&:blank?)

    "#{contract_line(contract)} — velocidade do plano: download #{speeds[0].presence || '-'}, upload #{speeds[1].presence || '-'}"
  end

  def contract_line(contract)
    [contract['contrato_id'] && "contrato_id #{contract['contrato_id']}", contract['plano_contratado'], contract['endereco_instalacao'],
     contract['contrato_status']].compact_blank.join(' — ')
  end
end
