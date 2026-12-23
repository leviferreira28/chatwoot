require 'rails_helper'

RSpec.describe Zapsign::WebhookJob do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let!(:document) do
    ZapsignDocument.create!(account: account, conversation: conversation, doc_token: 'doc-1', template_token: 'tpl-1', name: 'Termo Fibra')
  end

  it 'keeps the signed PDF in the conversation once everyone signed' do
    stub_request(:get, 'https://files.zapsign.example/doc-1.pdf').to_return(status: 200, body: '%PDF-1.4')

    described_class.perform_now(account.id, 'event_type' => 'doc_signed', 'token' => 'doc-1', 'status' => 'signed',
                                            'signed_file' => 'https://files.zapsign.example/doc-1.pdf')

    expect(document.reload.status).to eq('signed')
    note = conversation.messages.where(private: true).last
    expect(note.attachments.size).to eq(1)
  end

  it 'only updates the tab while signers are missing' do
    described_class.perform_now(account.id, 'event_type' => 'doc_signed', 'token' => 'doc-1', 'status' => 'pending')

    expect(document.reload.status).to eq('pending')
    expect(conversation.messages.where(private: true)).to be_empty
  end

  it 'notes a refusal' do
    described_class.perform_now(account.id, 'event_type' => 'doc_refused', 'token' => 'doc-1')

    expect(document.reload.status).to eq('refused')
    expect(conversation.messages.activity.last.content).to include('Termo Fibra')
  end

  it 'writes the notes in the account language' do
    account.update!(locale: 'pt_BR')

    described_class.perform_now(account.id, 'event_type' => 'doc_deleted', 'token' => 'doc-1')

    expect(conversation.messages.activity.last.content).to eq('Contrato "Termo Fibra" foi excluído na ZapSign')
  end
end
