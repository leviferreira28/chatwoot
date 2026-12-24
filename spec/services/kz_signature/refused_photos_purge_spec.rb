require 'rails_helper'

RSpec.describe KzSignature::RefusedPhotosPurge do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:request) { kz_signature_request(conversation) }

  def refused_note(created_at)
    note = conversation.messages.new(account: account, inbox: conversation.inbox, message_type: :outgoing, private: true,
                                     content: 'Não confere', created_at: created_at)
    note.attachments.new(account_id: account.id, file_type: :image,
                         file: { io: StringIO.new("\xFF\xD8\xFF".b), filename: 'selfie.jpg', content_type: 'image/jpeg' })
    note.save!
    note
  end

  before { ready_kz_signature(account).update!(refused_photos_days: 7) }

  it 'removes, while the contract waits, only the photos older than the days set, keeping the notes' do
    old = refused_note(8.days.ago)
    recent = refused_note(1.day.ago)
    request.update!(identity_check: { 'result' => 'mismatch', 'refused_notes' => [old.id, recent.id] })

    described_class.new(request).perform

    expect(old.reload.attachments).to be_empty
    today = Time.current.in_time_zone('America/Bahia').strftime('%d/%m/%Y')
    expect(old.content).to include('Não confere', I18n.t('kz_signature.identity_check.photos_removed', date: today))
    expect(recent.reload.attachments.count).to eq(1)
    expect(request.reload.identity_check).to include('result' => 'mismatch', 'refused_notes' => [recent.id])
  end

  it 'keeps the refused photos on a contract the team approved and the customer signed' do
    request.selfie.attach(io: StringIO.new("\xFF\xD8\xFF".b), filename: 's.jpeg', content_type: 'image/jpeg')
    request.update!(status: 'signed', identity_check: { 'retake' => false, 'refused' => { 'selfie' => request.selfie.blob.id } })

    described_class.new(request).perform

    expect(request.reload.selfie).to be_attached
    expect(KzSignatureRequest.with_refused_photos).to be_empty
  end

  it 'removes them all once the contract is canceled, from the notes and from the contract, leaving the daily run' do
    note = refused_note(1.hour.ago)
    request.selfie.attach(io: StringIO.new("\xFF\xD8\xFF".b), filename: 's.jpeg', content_type: 'image/jpeg')
    request.update!(identity_check: { 'refused_notes' => [note.id], 'retake' => true, 'refused' => { 'selfie' => request.selfie.blob.id } })

    expect { request.update!(status: 'canceled') }.to have_enqueued_job(KzSignature::RefusedPhotosPurgeJob).with(request.id)
    KzSignature::RefusedPhotosPurgeJob.perform_now

    expect(note.reload.attachments).to be_empty
    expect(request.reload.selfie).not_to be_attached
    expect(request.identity_check.keys).not_to include('refused_notes', 'refused')
    expect(KzSignatureRequest.with_refused_photos).to be_empty
  end
end
