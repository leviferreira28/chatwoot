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

  it 'removes them all once the contract is canceled, leaving the daily run' do
    note = refused_note(1.hour.ago)
    request.update!(identity_check: { 'refused_notes' => [note.id] })

    expect { request.update!(status: 'canceled') }.to have_enqueued_job(KzSignature::RefusedPhotosPurgeJob).with(request.id)
    KzSignature::RefusedPhotosPurgeJob.perform_now

    expect(note.reload.attachments).to be_empty
    expect(request.reload.identity_check).not_to have_key('refused_notes')
    expect(KzSignatureRequest.with_refused_photos).to be_empty
  end
end
