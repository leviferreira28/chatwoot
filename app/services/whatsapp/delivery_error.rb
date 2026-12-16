# The reason shown on a message the official API couldn't deliver. Meta's code 131026
# ("Message undeliverable") is what comes back for a number with no WhatsApp, since the
# official API has no way to ask beforehand; it also covers a customer on a very old app
# who hasn't accepted the current terms, so the text says "may".
module Whatsapp::DeliveryError
  UNDELIVERABLE = 131_026

  def self.describe(error)
    return "#{error[:code]}: #{I18n.t('errors.whatsapp.undeliverable')}" if error[:code].to_i == UNDELIVERABLE

    "#{error[:code]}: #{error[:title]}"
  end
end
