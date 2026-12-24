# Integração › KzSign (administrators): the company's A1 certificate, checked by
# kzsign before it is kept (who it belongs to and until when; the file and password are never
# sent back), the timestamp server, how long a signing link lasts and the AI credential and
# model of the identity check. Turning it off stops new
# sends; removing it erases the certificate and settings (the contract models stay), and only
# when no contract is waiting for the customer or being sealed, since sealing needs it.
class Api::V1::Accounts::KzSignatureSettingsController < Api::V1::Accounts::BaseController
  include KzSignatureFeature

  before_action :check_admin_authorization?
  before_action :fetch_setting

  def show
    render json: present
  end

  def update
    store_certificate if params[:certificate].present?
    @setting.assign_attributes(params.permit(:enabled, :tsa_url, :link_days, :ai_credential_id, :ai_model, :refused_photos_days).to_h)
    @setting.pdf_options = JSON.parse(params[:pdf_options]) if params[:pdf_options].present?
    @setting.save!
    render json: present
  rescue KzSignature::Client::Error => e
    render json: { error: I18n.t('kz_signature.errors.certificate', error: e.message) }, status: :unprocessable_entity
  rescue JSON::ParserError
    render json: { error: I18n.t('kz_signature.errors.options.invalid') }, status: :unprocessable_entity
  end

  def destroy
    waiting = @setting.contracts_in_progress.count
    return render json: { error: I18n.t('kz_signature.errors.remove_waiting', count: waiting) }, status: :unprocessable_entity if waiting.positive?

    @setting.destroy! if @setting.persisted?
    head :ok
  end

  private

  def fetch_setting
    @setting = KzSignatureSetting.for(Current.account)
  end

  def store_certificate
    data = params[:certificate].read
    password = params[:password].to_s
    info = KzSignature::Client.new.certificate(data, password)
    @setting.assign_attributes(certificate: Base64.strict_encode64(data), certificate_password: password,
                               certificate_subject: info['subject'], certificate_issuer: info['issuer'],
                               certificate_expires_at: Time.zone.parse(info['not_after'].to_s))
  end

  def present
    {
      configured: @setting.certificate?, ready: @setting.ready?, certificate_subject: @setting.certificate_subject,
      certificate_issuer: @setting.certificate_issuer, certificate_expires_at: @setting.certificate_expires_at,
      expiring_soon: @setting.expiring_soon?, tsa_url: @setting.tsa_url, default_tsa_url: KzSignatureSetting::DEFAULT_TSA_URL,
      link_days: @setting.link_days, enabled: @setting.enabled, contracts_in_progress: @setting.contracts_in_progress.count,
      pdf_options: @setting.pdf_settings, **@setting.ai_settings
    }
  end
end
