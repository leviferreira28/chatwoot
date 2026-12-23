# The values a contract model's fields start with, for the agent to check before sending:
# what the AI registered for a new customer (cadastro_prospect), the HubSoft customer and
# contract it found, and the contact. Each field of the model is matched by its variable or
# label ({{NOME COMPLETO}}, "CPF", "Endereço"...); what can't be matched starts empty.
class Zapsign::Prefill
  # Words of a field's name and the value they mean, first match wins (the mother's name before
  # the name, the birth date before the date)
  MATCHERS = [
    [/\b(cpf|cnpj|documento)\b/, 'cpf_cnpj'], [/\brg\b/, 'rg'], [/nascimento/, 'data_nascimento'], [/\bmae\b/, 'nome_mae'],
    [/e ?mail/, 'email'], [/telefone|celular|whatsapp|\bfone\b|contato/, 'telefone'], [/\bcep\b/, 'cep'],
    [/\bbairro\b/, 'bairro'], [/cidade|municipio/, 'cidade'], [/\b(uf|estado)\b/, 'uf'], [/\b(rua|logradouro)\b/, 'logradouro'],
    [/\bnumero\b|\bn\b/, 'numero'], [/endereco/, 'endereco'], [/referencia/, 'referencia'], [/plano/, 'plano'],
    [/valor|mensalidade|preco/, 'valor'], [/vencimento/, 'vencimento'], [/\bdata\b/, 'data'],
    [/nome|razao social|cliente|contratante/, 'nome']
  ].freeze

  pattr_initialize :conversation

  # [{ variable:, label:, required:, value: }] for the model's inputs
  def fields(inputs)
    Array(inputs).sort_by { |input| input['order'].to_i }.map do |input|
      { variable: input['variable'], label: input['label'].presence || input['variable'].to_s.delete('{}'),
        required: input['required'] == true, value: value_for(input).to_s }
    end
  end

  def values
    @values ||= contact_values.merge(customer_values).merge(prospect_values).compact_blank
  end

  private

  def value_for(input)
    words = normalize("#{input['variable']} #{input['label']}")
    key = MATCHERS.find { |pattern, _key| words.match?(pattern) }&.last
    key && values[key]
  end

  def normalize(text)
    I18n.transliterate(text.to_s).downcase.gsub(/[^a-z0-9]+/, ' ').strip
  end

  def state
    @state ||= AgentConversationState.for_conversation(conversation)
  end

  # A new customer the AI registered in HubSoft
  def prospect_values
    data = state.data['prospecto'].to_h
    person = data.slice('cpf_cnpj', 'rg', 'data_nascimento', 'nome_mae', 'email', 'telefone', 'referencia')
    person.merge('nome' => data['nome_cliente'], 'valor' => data['plano_valor'], 'vencimento' => data['dia_vencimento']&.to_s)
          .merge(prospect_address(data))
  end

  # The installation address: as registered, completed by the coverage check
  def prospect_address(data)
    checked = state.data['endereco_instalacao'].to_h
    address = %w[cep logradouro numero bairro cidade uf].index_with { |key| data[key].presence || checked[key].presence }
    address.merge('endereco' => address.values_at('logradouro', 'numero', 'bairro', 'cidade', 'uf', 'cep').compact_blank.join(', '))
  end

  # An existing HubSoft customer and the contract chosen in the conversation
  def customer_values
    customer = Array(state.data['clientes']).first.to_h
    contract = state.selected_contract.to_h
    { 'nome' => customer['nome_cliente'], 'cpf_cnpj' => customer['cpf_cnpj'], 'plano' => contract['plano_contratado'],
      'endereco' => contract['endereco_instalacao'], 'cep' => contract['cep_instalacao'] }.compact_blank
  end

  def contact_values
    contact = conversation.contact
    { 'nome' => contact&.name, 'email' => contact&.email, 'telefone' => contact&.phone_number.to_s.delete_prefix('+55').presence,
      'data' => I18n.l(Time.current.in_time_zone(AiAgents::TurnInput::TIME_ZONE).to_date, format: '%d/%m/%Y') }
  end
end
