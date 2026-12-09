require 'rails_helper'

RSpec.describe 'Media backup settings API', type: :request do
  let(:super_admin) { create(:super_admin) }
  let(:admin) { create(:user, account: create(:account), role: :administrator) }
  let(:url) { '/api/v1/media_backup_setting' }
  let(:bucket_params) do
    { media_backup_setting: { endpoint: 'https://s3.wasabisys.com', region: 'us-east-1', bucket: 'kznet-backup',
                              access_key_id: 'AKIA', secret_access_key: 'secret' } }
  end

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('media-backup-test-key-32-bytes!!')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  it 'saves the bucket without ever returning the secret' do
    patch url, params: bucket_params, headers: super_admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:success)
    expect(response.parsed_body).to include('configured' => true, 'bucket' => 'kznet-backup', 'secret_saved' => true)
    expect(response.parsed_body).not_to have_key('secret_access_key')
  end

  it 'rejects an endpoint without https' do
    patch url, params: { media_backup_setting: bucket_params[:media_backup_setting].merge(endpoint: 'http://minio.local') },
               headers: super_admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'queues a backup on demand' do
    MediaBackupSetting.create!(bucket_params[:media_backup_setting])

    expect { post "#{url}/run", headers: super_admin.create_new_auth_token, as: :json }.to have_enqueued_job(MediaBackup::RunJob)
  end

  it 'is only available to super admins' do
    get url, headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end
end
