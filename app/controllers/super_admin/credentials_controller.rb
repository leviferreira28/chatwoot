# Global credentials only: an account's own ones are managed in its Settings › Credenciais.
# Leaving the key blank on edit keeps the saved one. "Testar" makes one small call.
class SuperAdmin::CredentialsController < SuperAdmin::ApplicationController
  def scoped_resource
    Credential.global
  end

  def resource_params
    permitted = super
    permitted.delete(:api_key) if action_name == 'update' && permitted[:api_key].blank?
    permitted
  end

  def test
    result = Credentials::Tester.new(credential: Credential.global.find(params[:id])).perform
    message = if result[:ok]
                { notice: t('super_admin.credentials.test_ok') }
              else
                { alert: t('super_admin.credentials.test_failed', error: result[:error]) }
              end
    redirect_to super_admin_credential_path(params[:id]), flash: message
  end
end
