require 'rails_helper'

RSpec.describe AiAgents::StateContext do
  let(:state) { AgentConversationState.for_conversation(create(:conversation)) }
  let(:customers) do
    [{ 'cliente_id' => '7', 'nome_cliente' => 'ANA', 'cpf_cnpj' => '52998222585',
       'contratos' => [{ 'contrato_id' => '1', 'plano_contratado' => 'Fibra 400' }, { 'contrato_id' => '2' }] },
     { 'cliente_id' => '8', 'nome_cliente' => 'LEVI', 'cpf_cnpj' => '11144477540',
       'contratos' => [{ 'contrato_id' => '3', 'plano_contratado' => 'Fibra 60', 'plano_download' => '60 Mbps', 'plano_upload' => '30 Mbps' }] }]
  end

  it 'lists the records in the order the customer saw while none is chosen, so "1" finds its id' do
    state.store!('clientes' => customers)
    context = described_class.new(state)

    expect(context.customer).to include('1) cliente_id 7 — ANA — CPF/CNPJ final 2585', '2) cliente_id 8 — LEVI')
    expect(context.contract).to eq('nenhum')
  end

  it 'shows the chosen record and lists its contracts until one is selected' do
    state.store!('clientes' => customers, 'cliente_selecionado' => '7')
    context = described_class.new(state)

    expect(context.customer).to eq('cliente_id 7 — ANA — CPF/CNPJ final 2585')
    expect(context.contract).to include('1) contrato_id 1 — Fibra 400', '2) contrato_id 2')

    state.store!('contrato_selecionado' => '2')
    expect(described_class.new(state).contract).to eq('contrato_id 2')
  end

  it "keeps the chosen contract's plan speeds in every turn" do
    state.store!('clientes' => customers, 'cliente_selecionado' => '8', 'contrato_selecionado' => '3')

    expect(described_class.new(state).contract)
      .to eq('contrato_id 3 — Fibra 60 — velocidade do plano: download 60 Mbps, upload 30 Mbps')
  end

  it "keeps the identified record's registration data for the following turns, never while several wait" do
    registration = { 'rg' => '1234567', 'nome_mae' => 'MARIA', 'uso' => 'reaproveitar' }
    with_data = customers.map { |customer| customer.merge('dados_cadastro' => registration) }
    state.store!('clientes' => with_data)
    expect(described_class.new(state).customer).not_to include('dados_cadastro')
    state.store!('cliente_selecionado' => '8')
    expect(described_class.new(state).customer).not_to include('dados_cadastro')

    state.store!('clientes' => [with_data.last])
    expect(described_class.new(state).customer)
      .to eq("cliente_id 8 — LEVI — CPF/CNPJ final 7540 — dados_cadastro: #{registration.to_json}")
  end

  it 'says not identified when no record was found' do
    expect(described_class.new(state).customer).to eq('não identificado')
  end
end
