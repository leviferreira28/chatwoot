require 'rails_helper'

RSpec.describe AiAgents::Templates do
  it 'brings one ready-made agent per role, with the company and the agents as variables' do
    templates = described_class.all

    expect(templates.pluck(:role)).to eq(%w[comercial suporte triagem])
    templates.each do |template|
      expect(template[:tools] - AgentTools::Registry.names).to be_empty
      expect(template[:prompt]).to include('{{empresa}}', '«TROCAR')
      expect(template[:prompt] + template[:internal_base]).not_to include('KzNet', 'redirecionar_equipe_especializada')
    end
  end
end
