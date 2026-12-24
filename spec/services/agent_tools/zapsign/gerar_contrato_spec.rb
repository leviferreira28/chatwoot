require 'rails_helper'

RSpec.describe AgentTools::Zapsign::GerarContrato do
  let(:account) { create(:account) }
  let(:contact) { create(:contact, account: account, name: 'Maria Souza', phone_number: '+5575999990000') }
  let(:conversation) { create(:conversation, account: account, contact: contact) }
  let(:simulate) { false }
  let(:context) { AgentTools::Context.new(account: account, conversation: conversation, agent: 'Júlia', simulate: simulate) }
  let(:sale) do
    { 'modelo_termo' => 'TERMO_SCM_FIBRA', 'codigo_oferta' => 'FIBRA600', 'valor_mensal' => '119.90', 'dia_vencimento' => '10',
      'servicos_inclusos' => 'Wi-Fi 6, KzPlay' }
  end
  let(:document) { instance_double(ZapsignDocument, sign_url: 'https://app.zapsign.com.br/verificar/sig-1', name: 'Termo SCM') }

  def run(arguments = sale)
    AgentTools::Runner.new(context: context).perform('gerar_contrato', arguments)
  end

  def answer(answers, variable)
    answers.find { |item| item['variable'] == "{{#{variable}}}" }['value']
  end

  before do
    create(:credential, account: account, provider: 'zapsign', name: 'ZapSign', api_key: 'zs-token-123456')
    AgentToolSetting.for(account).update!(config: { 'contratos' => {
                                            'scm' => { 'modelo' => 'tpl-scm', 'nome' => 'Termo SCM',
                                                       'fixos' => { '{{versao_contrato_scm}}' => 'SCM-2024.12',
                                                                    '{{autoriza_mensagens_publicitarias}}' => 'Sim' } }
                                          } })
    context.state.store!('prospecto' => { 'nome_cliente' => 'Maria Souza', 'cpf_cnpj' => '52998224725', 'email' => 'maria@example.com',
                                          'logradouro' => 'Rua A', 'numero' => '10', 'bairro' => 'Centro' })
  end

  it 'generates the term in the model of its kind, with the fixed values and the registration, without sending the link itself' do
    sent = nil
    allow(Zapsign::SendContractService).to receive(:new) do |**args|
      sent = args
      instance_double(Zapsign::SendContractService, perform: document)
    end

    result = run

    expect(result).to include('success' => true, 'data' => { 'sign_url' => document.sign_url, 'contrato' => 'Termo SCM' })
    expect(sent).to include(template_token: 'tpl-scm', signer_name: 'Maria Souza', sent_by: 'Júlia', notify_customer: false)
    expect(answer(sent[:answers], 'cpf_cnpj_cliente')).to eq('52998224725')
    expect(answer(sent[:answers], 'versao_contrato_scm')).to eq('SCM-2024.12')
    expect(answer(sent[:answers], 'autoriza_mensagens_publicitarias')).to eq('Sim')
    expect(answer(sent[:answers], 'endereco_instalacao_cliente')).to eq('Rua A, 10, Centro')
    expect(answer(sent[:answers], 'valor_mensal_contratado')).to eq('119,90')
  end

  it 'never generates twice and logs only the field names' do
    allow(Zapsign::SendContractService).to receive(:new).and_return(instance_double(Zapsign::SendContractService, perform: document))

    run
    expect(run['message']).to eq(I18n.t('agent_tools.tools.gerar_contrato.ja_gerado'))
    expect(AgentToolRun.last.input).to eq('campos' => sale.keys.join(', '))
  end

  it 'hands over when ZapSign fails, and never tries again' do
    service = instance_double(Zapsign::SendContractService)
    allow(service).to receive(:perform).and_raise(Zapsign::SendContractService::Error, 'ZapSign não aceitou')
    allow(Zapsign::SendContractService).to receive(:new).and_return(service)

    expect(run).to include('success' => false, 'acao' => 'escalar')
    expect(run['message']).to eq(I18n.t('agent_tools.tools.gerar_contrato.incerto'))
  end

  it 'refuses a kind of term without a model, or an unknown one' do
    mobile = I18n.t('agent_tools.tools.gerar_contrato.termos.movel')
    expect(run(sale.merge('modelo_termo' => 'TERMO_KZMOVEL'))['message'])
      .to eq(I18n.t('agent_tools.tools.gerar_contrato.sem_modelo', termo: mobile, signer: 'ZapSign'))
    expect(run(sale.merge('modelo_termo' => 'X'))['message']).to eq(I18n.t('agent_tools.tools.gerar_contrato.termo_desconhecido'))
  end

  context 'when simulating' do
    let(:simulate) { true }

    it 'shows the fields it would send' do
      allow(Zapsign::SendContractService).to receive(:new)

      result = run

      expect(result['success']).to be(true)
      expect(answer(result.dig('data', 'campos'), 'nome_cliente')).to eq('Maria Souza')
      expect(Zapsign::SendContractService).not_to have_received(:new)
    end
  end

  it 'is available only with the ZapSign key' do
    expect(described_class.available?(account)).to be(true)
    expect(described_class.available?(create(:account))).to be(false)
  end

  describe 'with the KzSign as signer' do
    let(:request) { instance_double(KzSignatureRequest, link_url: 'https://kzchat.example/assinar#tok', name: 'Termo KzSign') }
    let!(:template) do
      ready_kz_signature(account)
      template = account.kz_signature_templates.new(name: 'Termo KzSign', variables: %w[nome_cliente], ai_group: 'scm',
                                                    fixed_values: { '{{versao_contrato_scm}}' => 'SCM-2025.01' })
      template.file.attach(io: StringIO.new('docx'), filename: 'termo.docx', content_type: KzSignatureTemplate::DOCX_TYPE)
      template.tap(&:save!)
    end

    before { AgentToolSetting.for(account).update!(config: AgentToolSetting.for(account).config.merge('assinador' => 'kzsign')) }

    it "fills the KzSign model marked for the kind of term, with its fixed values, and returns the signing page's link" do
      sent = nil
      allow(KzSignature::SendService).to receive(:new) do |**args|
        sent = args
        instance_double(KzSignature::SendService, perform: request)
      end

      expect(run).to include('success' => true, 'data' => { 'sign_url' => request.link_url, 'contrato' => 'Termo KzSign' })
      expect(sent).to include(template: template, signer_name: 'Maria Souza', sent_by: 'Júlia', notify_customer: false)
      expect(answer(sent[:answers], 'versao_contrato_scm')).to eq('SCM-2025.01')
    end

    it 'hands over when no KzSign model is marked for the kind of term' do
      template.update!(ai_group: nil)

      scm = I18n.t('agent_tools.tools.gerar_contrato.termos.scm')
      expect(run['message']).to eq(I18n.t('agent_tools.tools.gerar_contrato.sem_modelo', termo: scm, signer: 'KzSign'))
    end
  end
end
