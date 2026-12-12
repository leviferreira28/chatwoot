require 'rails_helper'

RSpec.describe 'Super Admin settings API', type: :request do
  let(:super_admin) { create(:super_admin) }

  describe 'GET /super_admin/settings/refresh' do
    before { sign_in(super_admin, scope: :super_admin) }

    it 'confirms the refresh when hub was reached' do
      allow(Internal::CheckNewVersionsJob).to receive(:perform_now).with(refresh_billing: true).and_return(true)

      get '/super_admin/settings/refresh'

      expect(response).to redirect_to(super_admin_settings_path)
      expect(flash[:notice]).to eq(I18n.t('super_admin.settings.refresh_succeeded'))
    end

    it 'says hub could not be reached when the sync failed' do
      allow(Internal::CheckNewVersionsJob).to receive(:perform_now).with(refresh_billing: true).and_return(false)

      get '/super_admin/settings/refresh'

      expect(response).to redirect_to(super_admin_settings_path)
      expect(flash[:alert]).to eq(I18n.t('super_admin.settings.refresh_failed'))
      expect(flash[:notice]).to be_nil
    end
  end

  describe 'GET /super_admin/settings' do
    before { sign_in(super_admin, scope: :super_admin) }

    it 'lists the settings by group, with the mail server, and leaves out what this edition cannot use' do
      get '/super_admin/settings'

      expect(response).to have_http_status(:success)
      expect(response.body).to include(I18n.t('super_admin.navigation.settings_groups.installation'))
      expect(response.body).to include(super_admin_smtp_setting_path)
      expect(response.body).not_to include(I18n.t('super_admin.settings.switch_to_enterprise'))
      expect(response.body).not_to include('discord.gg')
    end

    it "speaks the language of the super admin's account" do
      create(:account_user, user: super_admin, account: create(:account, locale: :pt_BR))

      get '/super_admin/settings'

      expect(response.body).to include(I18n.t('super_admin.smtp.title', locale: :pt_BR))
      expect(response.body).to include(I18n.t('super_admin.feature_list.captain.name', locale: :pt_BR))
    end
  end
end
