require 'rails_helper'

RSpec.describe Zapsign::Prefill do
  let(:account) { create(:account) }
  let(:contact) { create(:contact, account: account, name: 'Maria Silva', phone_number: '+5575999990000') }
  let(:conversation) { create(:conversation, account: account, contact: contact) }

  it 'fills the model fields from what the AI registered and the contact' do
    AgentConversationState.for_conversation(conversation).store!(
      'prospecto' => { 'nome_cliente' => 'Maria da Silva', 'cpf_cnpj' => '12345678909', 'nome_mae' => 'Ana', 'logradouro' => 'Rua A',
                       'numero' => '10', 'bairro' => 'Centro', 'plano_valor' => '99.90', 'dia_vencimento' => 10 },
      'endereco_instalacao' => { 'cidade' => 'Serrinha', 'uf' => 'BA', 'cep' => '48700000' }
    )
    inputs = [
      { 'variable' => '{{NOME COMPLETO}}', 'label' => 'Nome', 'order' => 1 }, { 'variable' => '{{CPF}}', 'label' => 'CPF', 'order' => 2 },
      { 'variable' => '{{NOME DA MAE}}', 'label' => 'Nome da mãe', 'order' => 3 },
      { 'variable' => '{{ENDERECO}}', 'label' => 'Endereço', 'order' => 4 },
      { 'variable' => '{{VALOR}}', 'label' => 'Mensalidade', 'order' => 5 }, { 'variable' => '{{OUTRO}}', 'label' => 'Outro', 'order' => 6 }
    ]

    values = described_class.new(conversation).fields(inputs).to_h { |field| [field[:variable], field[:value]] }

    expect(values).to eq('{{NOME COMPLETO}}' => 'Maria da Silva', '{{CPF}}' => '12345678909', '{{NOME DA MAE}}' => 'Ana',
                         '{{ENDERECO}}' => 'Rua A, 10, Centro, Serrinha, BA, 48700000', '{{VALOR}}' => '99.90', '{{OUTRO}}' => '')
  end
end
