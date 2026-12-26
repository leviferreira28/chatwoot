require 'rails_helper'

RSpec.describe AiAgents::Templates do
  it 'brings one ready-made agent per role, with the company and the agents as variables' do
    templates = described_class.all

    expect(templates.pluck(:role)).to eq(%w[comercial suporte triagem])
    templates.each do |template|
      expect(template[:tools] - AgentTools::Registry.names).to be_empty
      expect(template[:prompt]).to include('{{empresa}}')
      expect(template[:prompt] + template[:internal_base]).not_to include('«TROCAR')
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

    it 'fills the company lists, options and values' do
      cities = [{ 'cidade' => 'Feira de Santana', 'uf' => 'BA', 'cep' => '44000000' }, { 'cidade' => ' ', 'uf' => 'BA' }]
      agent = described_class.render('comercial', { 'cidades_cep' => cities, 'restricao' => false, 'fidelidade_meses' => '6 meses' })
      texts = agent[:prompt] + agent[:internal_base]

      expect(agent[:template_values]).to include('cidades_cep' => [cities.first], 'restricao' => '')
      expect(texts).to include('| Feira de Santana | BA | `44000000` |', '**Feira de Santana**', '*6 meses* de fidelidade', '{{vencimentos}}')
      expect(texts).not_to include('48700000', '60 Mbps', '[[')
    end

    it 'keeps the template lists and options when nothing is typed' do
      texts = described_class.render('comercial', {}).values_at(:prompt, :internal_base).join

      expect(texts).to include('**Serrinha** ou **Teofilândia**', '`48770000`', 'Plano Básico de 60 Mbps: só em Teofilândia', '*R$ 500,00*')
    end

    it 'keeps the version and the texts it made, to update the agent later' do
      agent = described_class.render('triagem', {})

      expect(agent[:template_version]).to eq(described_class.versions['triagem']).and match(/\A\h{12}\z/)
      expect(agent[:template_snapshot]).to eq(agent.slice(:handoff_description, :tools, :prompt, :internal_base))
    end

    it 'is nil for a template that does not exist' do
      expect(described_class.render('nenhum', {})).to be_nil
    end
  end
end
