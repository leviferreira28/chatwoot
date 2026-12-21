# When the main credential of an AI feature fails: keeps the last failure in the setting (the
# card in Inteligência artificial › Assistente e recursos shows it until the next save) and
# e-mails the administrators, at most once every EMAIL_INTERVAL per feature.
class AiFeatures::FailureAlert
  EMAIL_KEY = 'ai_features:failure_email:%<id>d'.freeze
  EMAIL_INTERVAL = 6.hours
  MAX_ERROR = 200

  pattr_initialize [:setting!, :model!, :error!]

  def perform
    # A setting that no longer validates (its key removed meanwhile) still gets the e-mail
    setting.update(settings: setting.settings.merge('last_failure' => failure))
    email if Redis::Alfred.set(format(EMAIL_KEY, id: setting.id), 1, nx: true, ex: EMAIL_INTERVAL)
    Rails.logger.warn("[AiFeatures] #{setting.feature}: #{model} failed (#{failure['error']})")
  end

  private

  def failure
    @failure ||= { 'at' => Time.current.iso8601, 'model' => model.to_s, 'error' => error.to_s.first(MAX_ERROR),
                   'reserve' => setting.fallback_credential.present? }
  end

  def email
    AdministratorNotifications::AiFallbackMailer.with(account: setting.account).main_failed(setting.feature, failure).deliver_later
  end
end
