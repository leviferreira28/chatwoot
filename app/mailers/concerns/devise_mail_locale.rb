# Account emails (first access, password reset, confirmation, unlock) in the language of
# the recipient's account, the same one the rest of KzChat uses for them; Devise alone
# would send them in the installation default (English). Prepended to Devise::Mailer in
# config/initializers/devise_mail_locale.rb.
module DeviseMailLocale
  def devise_mail(record, action, opts = {}, &)
    I18n.with_locale(recipient_locale(record)) { super }
  end

  private

  def recipient_locale(record)
    account = record.try(:account_users)&.first&.account
    locale_from_account(account) || I18n.default_locale
  end
end
