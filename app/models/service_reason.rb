# == Schema Information
#
# Table name: service_reasons
#
#  id                     :bigint           not null, primary key
#  active                 :boolean          default(TRUE), not null
#  auto_close             :boolean          default(FALSE), not null
#  description            :text             default(""), not null
#  disables_order         :boolean          default(FALSE), not null
#  instructions           :text             default(""), not null
#  label_title            :string
#  name                   :string           not null
#  priority               :integer
#  created_at             :datetime         not null
#  updated_at             :datetime         not null
#  account_id             :bigint           not null
#  hubsoft_order_type_id  :integer
#  hubsoft_ticket_type_id :integer
#  team_id                :bigint
#
# Indexes
#
#  index_service_reasons_on_account_id_and_name  (account_id,name) UNIQUE
#

# A reason of service ("Motivos de atendimento"): the AI agent picks one by its name when it
# transfers or closes a conversation, and KzChat applies the rest — the team, the label and,
# in HubSoft, the atendimento type and the service order (OS) type. The label is created in
# the account when it doesn't exist yet. Its priority (the conversation's, as in Chatwoot) is
# set when an AI agent hands the conversation to the team.
class ServiceReason < ApplicationRecord
  include KzAuditable
  include RegexHelper
  kz_audited screen: 'service_reasons', label: :name

  KZNET_TEMPLATE = Rails.root.join('config/agent_templates/kznet_service_reasons.yml')

  # The same values as Conversation#priority; none when nil
  enum :priority, { low: 0, medium: 1, high: 2, urgent: 3 }, prefix: true, validate: { allow_nil: true }

  belongs_to :account
  belongs_to :team, optional: true
  has_many :ai_agents, foreign_key: :default_reason_id, dependent: :nullify, inverse_of: :default_reason

  before_validation :normalize_name
  after_save :create_label, if: -> { label_title.present? && saved_change_to_label_title? }

  validates :name, presence: true, length: { maximum: 60 }, format: { with: /\A[a-z0-9_]+\z/ },
                   uniqueness: { scope: :account_id }
  validates :description, length: { maximum: 500 }
  validates :instructions, length: { maximum: 2000 }
  validates :label_title, length: { maximum: 255 }, format: { with: UNICODE_CHARACTER_NUMBER_HYPHEN_UNDERSCORE }, allow_blank: true
  validates :hubsoft_ticket_type_id, :hubsoft_order_type_id, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validate :team_of_the_account

  scope :ordered, -> { order(:name) }
  scope :active, -> { where(active: true) }

  # Creates the reasons of the KzNet template the account does not have yet, linking each one
  # to the account team of the same name; returns how many were created
  def self.import_kznet_template(account)
    existing = account.service_reasons.pluck(:name)
    teams = account.teams.index_by { |team| team.name.downcase }
    rows = YAML.safe_load_file(KZNET_TEMPLATE).reject { |row| existing.include?(row['name']) }
    transaction do
      rows.each { |row| account.service_reasons.create!(template_attributes(row, teams)) }
    end
    rows.size
  end

  def self.template_attributes(row, teams)
    {
      name: row['name'], description: row['description'], label_title: row['name'],
      team: teams[row['team'].to_s.downcase], hubsoft_ticket_type_id: row['ticket_type_id'], hubsoft_order_type_id: row['order_type_id'],
      auto_close: row['auto_close'] || false, priority: row['priority']
    }
  end
  private_class_method :template_attributes

  private

  def normalize_name
    self.name = name.to_s.strip.downcase.tr(' -', '__')
    self.label_title = label_title.to_s.strip.downcase.tr(' ', '_').presence
  end

  def create_label
    account.labels.find_or_create_by!(title: label_title)
  end

  def team_of_the_account
    errors.add(:team, :invalid) if team_id.present? && team&.account_id != account_id
  end
end
