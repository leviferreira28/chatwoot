require 'rails_helper'

RSpec.describe KzSignature::ContractText do
  def read(text)
    stub_request(:post, %r{/text\z}).to_return(status: 200, headers: { 'Content-Type' => 'application/json' }, body: { text: text }.to_json)
    contract = described_class.new('%PDF')
    [contract.name, contract.cpf]
  end

  it "reads the client's name and the CPF after it, as HubSoft writes them" do
    expect(read("Nome / Razão social MARIA SILVA\nCPF / CNPJ 01234567890\nCPF/CNPJ representante 99988877766"))
      .to eq(['MARIA SILVA', '01234567890'])
    expect(read("Representante CPF 99988877766\nNome do cliente MARIA SILVA CPF: 012.345.678-90")).to eq(['MARIA SILVA', '012.345.678-90'])
  end

  it 'reads nothing from a blank name label or a contract it cannot read' do
    expect(read("Nome completo:\nCPF: 01234567890")).to eq(['', ''])

    stub_request(:post, %r{/text\z}).to_return(status: 500)
    expect(described_class.new('%PDF').name).to eq('')
  end
end
