# E-mail to the administrators when a WhatsApp QR session drops by itself
class AdministratorNotifications::WhatsappQrMailer < AdministratorNotifications::BaseMailer
  def session_lost(inbox, phone_number)
    subject = I18n.t('whatsapp_qr.alerts.email_subject', inbox: inbox.name, locale: inbox.account.locale)
    send_notification(subject, action_url: inbox_url(inbox), meta: { 'inbox_name' => inbox.name, 'phone_number' => phone_number.to_s })
  end
end
