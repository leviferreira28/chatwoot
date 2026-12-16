# == Schema Information
#
# Table name: account_hubsoft_settings
#
#  id            :bigint           not null, primary key
#  base_url      :string           not null
#  client_id     :string           not null
#  client_secret :text             not null
#  enabled       :boolean          default(TRUE), not null
#  password      :text             not null
#  pix_key       :string
#  pix_key_type  :string
#  username      :string           not null
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  account_id    :bigint           not null
#
# Indexes
#
#  index_account_hubsoft_settings_on_account_id  (account_id) UNIQUE
#

# API access to the account's HubSoft ERP (customers, invoices, connection, trust
# unlock), created by the provider's HubSoft administrator. The PIX key is the one that
# receives the invoices, which the official WhatsApp API shows with the PIX code.
class AccountHubsoftSetting < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'hubsoft', label: ->(_record) { 'HubSoft' }

  PIX_KEY_TYPES = %w[CNPJ CPF EMAIL PHONE EVP].freeze
  # Payment promise (trust unlock): the most days an agent or the assistant may give
  DEFAULT_MAX_PROMISE_DAYS = 3
  MAX_PROMISE_DAYS_LIMIT = 30

  belongs_to :account

  encrypts :client_secret, :password
  store_accessor :rules, :max_promise_days, :show_pppoe_password

  validates :account_id, uniqueness: true
  validates :client_id, :client_secret, :username, :password, presence: true
  validate :base_url_uses_https
  validates :pix_key_type, inclusion: { in: PIX_KEY_TYPES }, allow_blank: true
  validates :pix_key_type, presence: true, if: -> { pix_key.present? }
  validates :max_promise_days, numericality: { only_integer: true, in: 1..MAX_PROMISE_DAYS_LIMIT }, allow_nil: true

  # The form sends the number as text; blank means the default
  def max_promise_days=(value)
    super(value.presence && value.to_i)
  end

  # The PPPoE password shows in the "Rede" tab unless the administrator turned it off
  def pppoe_password_visible?
    show_pppoe_password.nil? || ActiveModel::Type::Boolean.new.cast(show_pppoe_password)
  end

  def show_pppoe_password=(value)
    super(ActiveModel::Type::Boolean.new.cast(value))
  end

  def promise_days_limit
    max_promise_days.presence&.to_i || DEFAULT_MAX_PROMISE_DAYS
  end

  def api_url
    base_url.delete_suffix('/')
  end

  private

  def base_url_uses_https
    uri = URI.parse(base_url.to_s)
    return if uri.scheme == 'https' && uri.host.present?

    errors.add(:base_url, I18n.t('hubsoft.errors.base_url'))
  rescue URI::InvalidURIError
    errors.add(:base_url, I18n.t('hubsoft.errors.base_url'))
  end
end
