require 'rails_helper'

RSpec.describe 'Super Admin media backup settings', type: :request do
  let(:super_admin) { create(:super_admin) }
  let(:url) { '/super_admin/media_backup_setting' }
  let(:account) { create(:account, name: 'KzNet') }
  let(:bucket_params) do
    { media_backup_setting: { endpoint: 'https://s3.wasabisys.com', region: 'us-east-1', bucket: 'kznet-backup',
                              access_key_id: 'AKIA', secret_access_key: 'segredo', all_accounts: 'true' } }
  end

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('media-backup-test-key-32-bytes!!')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  it 'needs a signed-in super admin' do
    get url

    expect(response).to redirect_to(new_super_admin_session_path)
  end

  context 'with a signed-in super admin' do
    before { sign_in(super_admin, scope: :super_admin) }

    it 'saves the bucket for the chosen tenants only' do
      account
      params = bucket_params.deep_merge(media_backup_setting: { all_accounts: 'false', account_ids: ['', account.id.to_s] })

      patch url, params: params

      expect(response).to redirect_to(url)
      expect(MediaBackupSetting.first).to have_attributes(all_accounts: false, account_ids: [account.id], bucket: 'kznet-backup')
    end

    it 'asks for a tenant when not all of them are backed up' do
      patch url, params: bucket_params.deep_merge(media_backup_setting: { all_accounts: 'false', account_ids: [''] })

      expect(response).to have_http_status(:unprocessable_entity)
      expect(MediaBackupSetting.count).to eq(0)
    end

    it 'keeps the saved secret when the field is left blank, and shows the page' do
      MediaBackupSetting.create!(bucket_params[:media_backup_setting].merge(all_accounts: true))

      patch url, params: bucket_params.deep_merge(media_backup_setting: { secret_access_key: '', bucket: 'outro-bucket' })
      get url

      expect(MediaBackupSetting.first).to have_attributes(secret_access_key: 'segredo', bucket: 'outro-bucket')
      expect(response.body).not_to include('segredo')
    end

    it 'queues a backup run' do
      MediaBackupSetting.create!(bucket_params[:media_backup_setting].merge(all_accounts: true))

      expect { post "#{url}/run" }.to have_enqueued_job(MediaBackup::RunJob)
    end
  end
end
