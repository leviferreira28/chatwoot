require 'rails_helper'

RSpec.describe QualityAudit::Transcript do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox) }
  let(:ana) { create(:user, account: account, name: 'Ana') }
  let(:bia) { create(:user, account: account, name: 'Bia') }

  def message(**attributes)
    create(:message, account: account, inbox: inbox, conversation: conversation, **attributes)
  end

  it 'labels each line, masks personal data and keeps the audited attendant apart' do
    message(message_type: :incoming, content: 'Meu CPF é 123.456.789-09')
    message(message_type: :outgoing, content: 'Olá, sou a assistente', content_attributes: { 'ai_agent' => { 'id' => 1, 'name' => 'K-Zé' } })
    message(message_type: :outgoing, sender: ana, content: "*Ana*:\nSua senha: abc123")
    message(message_type: :outgoing, sender: bia, content: 'Passando para o financeiro')
    message(message_type: :outgoing, sender: ana, private: true, content: 'Cliente pediu retorno')

    text = described_class.new(conversation: conversation, user: ana).text

    expect(text).to include("Atendimento: #{conversation.display_id}", 'CLIENTE: Meu CPF é [CPF]', 'IA (agente de IA, não auditar): Olá')
    expect(text).to include('ATENDENTE AUDITADO (Ana): Sua senha: [OCULTO]', 'ATENDENTE de Bia (não auditado): Passando')
    expect(text).to include('NOTA INTERNA AUDITADO (Ana): Cliente pediu retorno', 'Respostas do atendente auditado: 1')
    expect(text).not_to include('abc123', '123.456.789-09')
  end

  it 'reads transcribed audios and limits the audit when most replies are audios without text' do
    reply = message(message_type: :outgoing, sender: ana, content: nil)
    reply.attachments.create!(account_id: account.id, file_type: :audio, meta: { 'transcribed_text' => 'Pode reiniciar o roteador' })
    message(message_type: :outgoing, sender: ana, content: nil).attachments.create!(account_id: account.id, file_type: :audio)
    transcript = described_class.new(conversation: conversation, user: ana)

    expect(transcript.text).to include('[áudio transcrito] Pode reiniciar o roteador', '[ÁUDIO sem transcrição]')
    expect(transcript.text).to include('Avaliação limitada por áudio: SIM')
    expect(transcript).to be_audio_limited
  end
end
