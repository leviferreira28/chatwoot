# The values a contract model's fields start with, for the agent to check before sending:
# what the AI registered for a new customer (cadastro_prospect), the HubSoft customer and
# contract it found, and the contact. The model's fixed values (Ferramentas › ZapSign) come
# first, then the variables of the KzNet terms by their exact name ({{nome_cliente}}), then
# any other field by the words of its variable or label ({{NOME COMPLETO}}, "CPF"...), except
# fields about something else (representante, vigência, oferta...); the rest starts empty.
class Zapsign::Prefill
  EXACT = {
    'nome_cliente' => 'nome', 'cpf_cnpj_cliente' => 'cpf_cnpj', 'rg_ie_cliente' => 'rg', 'data_nascimento_cliente' => 'data_nascimento',
    'telefone_cliente' => 'telefone', 'email_cliente' => 'email', 'endereco_instalacao_cliente' => 'endereco',
    'endereco_cobranca_cliente' => 'endereco', 'dia_vencimento' => 'vencimento', 'valor_mensal_contratado' => 'valor',
    'data_venda_descritivo' => 'data_extenso'
  }.freeze
  # Words of fields that only look like a customer's data
  OTHER_SUBJECT = /representante|secundario|contrato|vigencia|apos|beneficio|promocao|oferta|versao|multa|reposicao|recarga|
                   franquia|movel|portabilidade|operadora|descricao|codigo|prazo|central/x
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

  # [{ variable:, label:, required:, value: }] for the model's inputs; fixed: { '{{var}}' => value }
  def fields(inputs, fixed: {})
    Array(inputs).sort_by { |input| input['order'].to_i }.map do |input|
      { variable: input['variable'], label: input['label'].presence || input['variable'].to_s.delete('{}'),
        required: input['required'] == true, value: (fixed[input['variable']].presence || value_for(input)).to_s }
    end
  end

  # The installation address the AI registered, completed by the coverage check, in one line
  def self.prospect_address(state)
    data = state.data['prospecto'].to_h
    checked = state.data['endereco_instalacao'].to_h
    address = %w[cep logradouro numero bairro cidade uf].index_with { |key| data[key].presence || checked[key].presence }
    address.merge('endereco' => address.values_at('logradouro', 'numero', 'bairro', 'cidade', 'uf', 'cep').compact_blank.join(', '))
  end

  def values
    @values ||= [contact_values, customer_values, prospect_values].map(&:compact_blank).reduce(:merge)
  end

  private

  def value_for(input)
    exact = EXACT[input['variable'].to_s.delete('{} ')]
    return values[exact] if exact

    words = normalize("#{input['variable']} #{input['label']}")
    return if words.match?(OTHER_SUBJECT)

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
          .merge(self.class.prospect_address(state))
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
    today = Time.current.in_time_zone(AiAgents::TurnInput::TIME_ZONE).to_date
    { 'nome' => contact&.name, 'email' => contact&.email, 'telefone' => contact&.phone_number.to_s.delete_prefix('+55').presence,
      'data' => today.strftime('%d/%m/%Y'), 'data_extenso' => Zapsign::ContractData.long_date(today) }
  end
end
