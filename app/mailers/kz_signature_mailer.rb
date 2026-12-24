# The KzSign verification code by e-mail (KzSignature::Otp), from the account's mail server.
# Not logged with the address, and the code is never in a queued job.
class KzSignatureMailer < ApplicationMailer
  def otp_code(signature_request, code)
    raise KzSignature::Otp::Error, :email_unavailable unless smtp_config_set_or_development?

    @signature_request = signature_request
    @code = code
    mail(to: signature_request.signer_email,
         subject: I18n.t('kz_signature.email.subject', code: code, company: signature_request.account.name)) do |format|
      format.html { render }
    end
  end

  private

  def liquid_locals
    super.merge(code: @code, contract: @signature_request.name, company: @signature_request.account.name,
                name: @signature_request.signer_name, minutes: KzSignatureRequest::OTP_VALID_MINUTES,
                intro: I18n.t('kz_signature.email.intro', contract: @signature_request.name, company: @signature_request.account.name),
                expires: I18n.t('kz_signature.email.expires', minutes: KzSignatureRequest::OTP_VALID_MINUTES),
                warning: I18n.t('kz_signature.email.warning'))
  end
end
