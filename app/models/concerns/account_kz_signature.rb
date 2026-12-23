# The contracts an account sends for signature: through ZapSign, and with the Assinatura
# KzChat (its certificate and settings, contract models and the contracts sent)
module AccountKzSignature
  extend ActiveSupport::Concern

  included do
    has_many :zapsign_documents, dependent: :destroy_async
    has_one :kz_signature_setting, dependent: :destroy_async
    has_many :kz_signature_templates, dependent: :destroy_async
    has_many :kz_signature_requests, dependent: :destroy_async
  end
end
