# E-mail to the administrators when the main credential of an AI feature fails
class AdministratorNotifications::AiFallbackMailer < AdministratorNotifications::BaseMailer
  def main_failed(feature, failure)
    name = I18n.t("ai_features.names.#{feature}", locale: Current.account.locale)
    subject = I18n.t('ai_features.alerts.email_subject', feature: name, locale: Current.account.locale)
    meta = { 'feature' => name, 'model' => failure['model'], 'error' => failure['error'], 'reserve' => failure['reserve'] }
    send_notification(subject, action_url: settings_url('ia'), meta: meta)
  end
end
