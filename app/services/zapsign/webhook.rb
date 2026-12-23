# Where ZapSign tells KzChat about a contract (Webhooks::ZapsignController) and the header that
# proves it is ZapSign: a secret derived from the account, never stored nor shown.
module Zapsign::Webhook
  module_function

  def url(account)
    "#{ENV.fetch('FRONTEND_URL', '')}/webhooks/zapsign/#{account.id}"
  end

  def secret(account)
    OpenSSL::HMAC.hexdigest('SHA256', Rails.application.secret_key_base, "zapsign-webhook-#{account.id}")
  end

  def valid?(account, authorization)
    ActiveSupport::SecurityUtils.secure_compare(authorization.to_s, "Bearer #{secret(account)}")
  end
end
