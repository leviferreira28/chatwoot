# What the AI agent's tools learned in one conversation: the HubSoft customer(s) found, their
# contracts, the selected one and the invoices listed, so the next tool uses the same data
# instead of asking HubSoft again. A test session of the Tools screen keeps its state by user,
# without a conversation. Passwords are never kept here.
class AgentConversationState < ApplicationRecord
  belongs_to :account
  belongs_to :conversation, optional: true
  belongs_to :user, optional: true

  def self.for_conversation(conversation)
    find_or_create_by!(account_id: conversation.account_id, conversation: conversation)
  end

  def self.for_test(account, user)
    find_or_create_by!(account: account, user: user, conversation_id: nil)
  end

  def customers
    Array(data['clientes'])
  end

  def contracts
    customers.flat_map { |customer| Array(customer['contratos']) }
  end

  def find_contract(contract_id)
    contracts.find { |contract| contract['contrato_id'].to_s == contract_id.to_s }
  end

  def selected_contract
    find_contract(data['contrato_selecionado'])
  end

  # The customer whose CPF/CNPJ lists the invoices: the selected contract's, the one the
  # customer chose among several, or the only one
  def invoice_customer
    selected = selected_contract
    return customers.find { |customer| Array(customer['contratos']).include?(selected) } if selected

    chosen = customers.find { |customer| customer['cliente_id'].to_s == data['cliente_selecionado'].to_s }
    chosen || (customers.one? ? customers.first : nil)
  end

  def invoices
    Array(data['faturas'])
  end

  def find_invoice(invoice_id)
    invoices.find { |invoice| invoice['id_fatura'].to_s == invoice_id.to_s }
  end

  def counter(name)
    data.dig('contadores', name).to_i
  end

  # Read again under a row lock before writing: the AI's turn and its tools keep their own
  # copies, and a write from an old copy would undo what the other saved
  def store!(changes)
    changes = changes.stringify_keys
    with_lock { update!(data: data.merge(changes)) }
    show_selected_service(changes['contrato_selecionado']) if changes['contrato_selecionado'].present?
    show_selected_customer(changes['cliente_selecionado']) if changes['cliente_selecionado'].present?
  end

  def bump_counter!(name)
    store!('contadores' => data.fetch('contadores', {}).merge(name => counter(name) + 1))
  end

  def reset!
    with_lock { update!(data: {}) }
  end

  private

  # The contract the AI chose is the service of the HubSoft panel (conversation attribute
  # hubsoft_servico_id), the same one the team would pick there
  def show_selected_service(contract_id)
    return if conversation.nil?

    attribute = Hubsoft::CustomerLookupService::SELECTED_SERVICE_ATTRIBUTE
    return if conversation.custom_attributes&.dig(attribute).to_s == contract_id.to_s

    conversation.update!(custom_attributes: (conversation.custom_attributes || {}).merge(attribute => contract_id.to_i))
  end

  # The registration the AI identified, even with no contract chosen (a new order): its CPF/CNPJ
  # becomes the conversation's, which the HubSoft panel searches when no service is saved
  def show_selected_customer(customer_id)
    customer = customers.find { |item| item['cliente_id'].to_s == customer_id.to_s }
    document = customer&.dig('cpf_cnpj').to_s.gsub(/\D/, '')
    return if conversation.nil? || document.blank?

    attribute = Hubsoft::CustomerLookupService::DOCUMENT_ATTRIBUTES.first
    return if conversation.custom_attributes&.dig(attribute).to_s == document

    conversation.update!(custom_attributes: (conversation.custom_attributes || {}).merge(attribute => document))
  end
end
