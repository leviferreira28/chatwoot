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

  describe '.render' do
    it 'keeps the template defaults when nothing is typed' do
      agent = described_class.render('triagem', {})

      expect(agent[:template_values]).to include('tv' => 'KzPlay', 'tv_parceira' => 'CDNTV', 'cidades' => 'Serrinha ou Teofilândia')
      expect(agent[:tools]).to include('enviar_login_kzplay')
      expect(agent[:prompt] + agent[:internal_base]).to include('KzPlay')
      expect(agent[:prompt] + agent[:internal_base] + agent[:handoff_description]).not_to include('[[')
    end

    it 'takes a product turned off out of the texts and the tools, with the products that need it' do
      agent = described_class.render('suporte', { 'tv' => false, 'tv_parceira' => 'Parceira' })
      texts = agent[:prompt] + agent[:internal_base] + agent[:handoff_description]

      expect(agent[:template_values]).to include('tv' => '', 'tv_parceira' => '')
      expect(agent[:tools]).not_to include('enviar_login_kzplay')
      expect(texts).not_to include('KzPlay', 'CDNTV', 'Parceira', '[[')
    end

    it 'puts the names typed in place of the defaults' do
      agent = described_class.render('comercial', { 'movel' => 'Chip Net', 'livros' => false, 'cidades' => 'Feira de Santana' })
      texts = agent[:prompt] + agent[:internal_base]

      expect(texts).to include('Chip Net')
      expect(texts).not_to include('KzMóvel', 'AyA Books')
    end

    it 'is nil for a template that does not exist' do
      expect(described_class.render('nenhum', {})).to be_nil
    end
  end
end
