require 'rails_helper'

RSpec.describe 'AgentTools HubSoft invoices' do # rubocop:disable RSpec/DescribeClass
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:client) { instance_double(Hubsoft::Client) }
  let(:context) { AgentTools::Context.new(account: account, conversation: conversation, agent: 'Katia') }
  let(:today) { Time.find_zone('America/Bahia').today }

  def invoice(id, service_id, due, extra = {})
    { 'id_fatura' => id, 'data_vencimento' => due.strftime('%d/%m/%Y'), 'valor' => '89,90', 'status' => 'aberto', 'quitado' => false,
      'link' => "https://hubsoft/pdf/#{id}", 'pix_copia_cola' => "PIX#{id}",
      'cliente' => { 'nome_razaosocial' => 'Maria', 'servico' => service(service_id) } }.merge(extra)
  end

  def service(service_id)
    { 'id_cliente_servico' => service_id, 'nome' => 'Fibra', 'endereco_instalacao' => "Rua #{service_id}" }
  end

  def run(name, arguments = {})
    AgentTools::Runner.new(context: context).perform(name, arguments)
  end

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('hubsoft-setting-test-key-32-byte')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  before do
    account.create_hubsoft_setting!(base_url: 'https://api.kznet.hubsoft.com.br', client_id: '89', client_secret: 'secret',
                                    username: 'api@kznet', password: 'pass')
    allow(Hubsoft::Client).to receive(:new).and_return(client)
    context.state.store!('clientes' => [{ 'cliente_id' => '7', 'cpf_cnpj' => '52998224725',
                                          'contratos' => [{ 'contrato_id' => '1' }, { 'contrato_id' => '2' }] }])
  end

  it 'offers per service the overdue invoices or only the next one, numbered in one sequence, without the PIX code' do
    invoices = [invoice(10, 1, today - 40), invoice(11, 1, today - 10), invoice(12, 1, today + 20),
                invoice(20, 2, today + 5), invoice(21, 2, today + 35), invoice(30, 2, today - 3, 'status' => 'pago')]
    allow(client).to receive(:get).and_return('faturas' => invoices)

    result = run('listar_faturas_cliente')

    listed = result.dig('data', 'enderecos').flat_map { |group| group['faturas'] }
    expect(listed.pluck('id_fatura', 'numero')).to eq([%w[10 1], %w[11 2], %w[20 3]].map { |id, number| [id, number.to_i] })
    expect(result.to_json).not_to include('PIX10', 'hubsoft/pdf')
    expect(result['message']).to eq(I18n.t('agent_tools.tools.listar_faturas_cliente.multiplas'))
    expect(client).to have_received(:get).with('cliente/financeiro', hash_including(busca: 'cpf_cnpj', termo_busca: '52998224725'))
  end

  it 'lists by the customer the client chose when the number has more than one' do
    context.state.store!('clientes' => [{ 'cliente_id' => '7', 'cpf_cnpj' => '52998224725', 'contratos' => [] },
                                        { 'cliente_id' => '8', 'cpf_cnpj' => '11144477735', 'contratos' => [] }])
    allow(client).to receive(:get).and_return('faturas' => [invoice(10, 1, today + 5)])

    refusal = run('listar_faturas_cliente')
    expect(refusal['message']).to eq(I18n.t('agent_tools.tools.listar_faturas_cliente.escolha_cliente'))
    expect(refusal.dig('data', 'clientes').pluck('cliente_id', 'cpf_cnpj_final')).to eq([%w[7 4725], %w[8 7735]])
    expect(run('listar_faturas_cliente', 'cliente_id' => '99')['message'])
      .to eq(I18n.t('agent_tools.tools.listar_faturas_cliente.cliente_invalido'))

    run('listar_faturas_cliente', 'cliente_id' => '8')

    expect(client).to have_received(:get).with('cliente/financeiro', hash_including(termo_busca: '11144477735'))
  end

  it 'drops a contract selected before when the client chooses another customer' do
    context.state.store!('clientes' => [{ 'cliente_id' => '7', 'cpf_cnpj' => '52998224725', 'contratos' => [{ 'contrato_id' => '1' }] },
                                        { 'cliente_id' => '8', 'cpf_cnpj' => '11144477735', 'contratos' => [] }],
                         'contrato_selecionado' => '1')
    allow(client).to receive(:get).and_return('faturas' => [invoice(10, 1, today + 5)])

    run('listar_faturas_cliente', 'cliente_id' => '8')

    expect(client).to have_received(:get).with('cliente/financeiro', hash_including(termo_busca: '11144477735'))
    expect(context.state.reload.selected_contract).to be_nil
  end

  it 'answers when there is no open invoice' do
    allow(client).to receive(:get).and_raise(Hubsoft::Client::EmptyResult, 'Nenhuma fatura')

    result = run('listar_faturas_cliente')

    expect(result).to include('success' => false, 'message' => I18n.t('agent_tools.tools.listar_faturas_cliente.sem_fatura'))
  end

  def stub_pdf_download
    download = instance_double(Hubsoft::InvoicePdfDownload)
    allow(Hubsoft::InvoicePdfDownload).to receive(:new).with('https://hubsoft/pdf/10').and_return(download)
    allow(download).to receive(:upload) do |name|
      ActiveStorage::Blob.create_and_upload!(io: StringIO.new('%PDF-1.4'), filename: name, content_type: 'application/pdf')
    end
  end

  it 'sends a listed invoice (summary, PDF, QR code and PIX) and selects its contract' do
    allow(client).to receive(:get).and_return('faturas' => [invoice(10, 2, today - 5)])
    stub_pdf_download
    stub_request(:get, %r{api\.qrserver\.com/v1/create-qr-code/}).to_return(status: 200, body: "\x89PNG\r\nimg".b)
    run('listar_faturas_cliente')

    result = perform_enqueued_jobs(only: AgentTools::PacedSendJob) { run('enviar_fatura_cliente', 'id_fatura' => '10') }

    outgoing = conversation.messages.outgoing.order(:id).to_a
    expect(result['success']).to be(true)
    # Summary, PDF, then a few seconds apart the QR code image and the PIX button, as in n8n
    expect(outgoing.size).to eq(4)
    expect(outgoing.second.attachments.first.file.content_type).to eq('application/pdf')
    expect(outgoing.third.content).to eq(I18n.t('agent_tools.tools.enviar_fatura_cliente.qrcode'))
    expect(outgoing.third.attachments.first.file.content_type).to eq('image/png')
    expect(outgoing.last.content_attributes['kz_interactive']).to include('type' => 'pix', 'code' => 'PIX10', 'amount' => 89.9)
    expect(context.state.reload.data['contrato_selecionado']).to eq('2')
  end

  it 'refuses an invoice that was not listed' do
    allow(client).to receive(:get).and_return('faturas' => [invoice(10, 2, today - 5)])
    run('listar_faturas_cliente')

    expect(run('enviar_fatura_cliente', 'id_fatura' => '999')['success']).to be(false)
  end

  it 'queues the QR code and the PIX in one chain, and makes the AI reply wait for them' do
    allow(client).to receive(:get).and_return('faturas' => [invoice(10, 2, today - 5)])
    stub_pdf_download
    run('listar_faturas_cliente')

    expect { run('enviar_fatura_cliente', 'id_fatura' => '10') }.to have_enqueued_job(AgentTools::PacedSendJob).exactly(:once)
    expect(Redis::Alfred.llen(format(AgentTools::Sender::QUEUE_KEY, id: conversation.id))).to eq(2)
    expect(AgentTools::Sender.busy?(conversation)).to be(true)
  end
end
