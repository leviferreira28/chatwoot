require 'rails_helper'

RSpec.describe Assistant::Tools::Knowledge do
  let(:account) { create(:account) }
  let(:help) { described_class.new(account: account).tools.find { |tool| tool.name == 'kzchat_help' } }

  it "answers with a settings screen's help and the hints of its fields" do
    answer = help.call({ query: 'onde adiciono o número de teste para /sair e /limpar' })

    expect(answer).to include('Filtros de mensagens')
    expect(answer).to include('Só para estes números')
  end
end
