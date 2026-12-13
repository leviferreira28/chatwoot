require 'rails_helper'

RSpec.describe MediaBackup::RunService do
  let(:setting) do
    MediaBackupSetting.create!(region: 'us-east-1', bucket: 'kznet-backup', prefix: 'chatwoot', access_key_id: 'AKIA', secret_access_key: 'secret')
  end
  let(:client) { Aws::S3::Client.new(stub_responses: true) }
  let!(:old_blob) { ActiveStorage::Blob.create_and_upload!(io: StringIO.new('antigo'), filename: 'antigo.txt') }

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('media-backup-test-key-32-bytes!!')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  before do
    require 'aws-sdk-s3'
    allow(setting).to receive(:s3_client).and_return(client)
  end

  it 'copies only files uploaded since the last run, keeping the storage layout' do
    setting.update!(last_blob_id: old_blob.id)
    new_blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new('áudio'), filename: 'Áudio cliente.ogg', content_type: 'audio/ogg')

    described_class.new(setting: setting).perform

    uploads = client.api_requests.select { |request| request[:operation_name] == :put_object }
    expect(uploads.pluck(:params).pluck(:key)).to eq(["chatwoot/#{new_blob.key[0..1]}/#{new_blob.key[2..3]}/#{new_blob.key}"])
    expect(uploads.first[:params][:metadata]).to eq('filename' => 'Audio cliente.ogg')
    expect(setting.reload).to have_attributes(last_blob_id: new_blob.id, backed_up_count: 1, last_error: nil)
  end

  it 'copies only the files of the chosen tenants and restarts when the choice changes' do
    chosen = create(:account)
    other = create(:account)
    chosen_file = create(:message, account: chosen).attachments.create!(account: chosen, file_type: :image,
                                                                        file: { io: StringIO.new('foto'), filename: 'a.jpg' })
    create(:message, account: other).attachments.create!(account: other, file_type: :image,
                                                         file: { io: StringIO.new('outra'), filename: 'b.jpg' })
    setting.update!(last_blob_id: old_blob.id)
    setting.update!(all_accounts: false, account_ids: [chosen.id])

    expect(setting.last_blob_id).to eq(0)
    described_class.new(setting: setting).perform

    uploads = client.api_requests.select { |request| request[:operation_name] == :put_object }
    expect(uploads.pluck(:params).pluck(:key)).to eq([setting.object_key(chosen_file.file.blob.key)])
  end

  it 'records the storage error and keeps the progress' do
    client.stub_responses(:put_object, 'AccessDenied')

    described_class.new(setting: setting).perform

    expect(setting.reload.last_error).to be_present
    expect(setting.last_blob_id).to eq(0)
  end
end
