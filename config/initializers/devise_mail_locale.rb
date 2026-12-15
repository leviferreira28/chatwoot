Rails.application.config.to_prepare do
  Devise::Mailer.prepend(DeviseMailLocale) unless Devise::Mailer <= DeviseMailLocale
end
