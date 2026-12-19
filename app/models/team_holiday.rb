# == Schema Information
#
# Table name: team_holidays
#
#  id            :bigint           not null, primary key
#  all_day       :boolean          default(TRUE), not null
#  automatic     :boolean          default(FALSE), not null
#  city          :string
#  date          :date
#  ends_at       :datetime
#  holiday_scope :string           default("national"), not null
#  name          :string           not null
#  starts_at     :datetime
#  state         :string
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  account_id    :bigint           not null
#  team_id       :bigint
#
# Indexes
#
#  index_team_holidays_on_account_id_and_date     (account_id,date)
#  index_team_holidays_on_account_id_and_ends_at  (account_id,ends_at)
#

# A day or a period when a team (or every team, when team is empty) is closed.
# All-day holidays use the date in each team's time zone; periods use exact times.
# A holiday is national, state (with the UF) or municipal (with the UF and the city).
class TeamHoliday < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'holiday', label: :name

  SCOPES = %w[national state municipal].freeze
  STATES = %w[AC AL AP AM BA CE DF ES GO MA MT MS MG PA PB PR PE PI RJ RN RS RO RR SC SP SE TO].freeze

  belongs_to :account
  belongs_to :team, optional: true

  validates :name, presence: true
  validates :holiday_scope, inclusion: { in: SCOPES }
  validates :state, inclusion: { in: STATES }, unless: :national?
  validates :city, presence: true, if: -> { holiday_scope == 'municipal' }
  validates :date, presence: true, if: :all_day?
  validates :starts_at, :ends_at, presence: true, unless: :all_day?
  validate :ends_after_start, unless: :all_day?
  validate :team_belongs_to_account

  before_save :clear_unused_fields

  # All-day holidays follow the team's holiday hours; a period always closes
  scope :all_day_on, ->(local_date) { where(all_day: true, date: local_date) }
  scope :period_covering, lambda { |time|
    holidays = arel_table
    where(all_day: false).where(holidays[:starts_at].lteq(time).and(holidays[:ends_at].gt(time)))
  }

  private

  def ends_after_start
    return if starts_at.blank? || ends_at.blank? || ends_at > starts_at

    errors.add(:ends_at, I18n.t('teams.errors.holiday_end_before_start'))
  end

  def team_belongs_to_account
    return if team.nil? || team.account_id == account_id

    errors.add(:team, I18n.t('teams.errors.holiday_team_not_found'))
  end

  def national?
    holiday_scope == 'national'
  end

  def clear_unused_fields
    self.state = nil if national?
    self.city = nil unless holiday_scope == 'municipal'
    if all_day?
      self.starts_at = nil
      self.ends_at = nil
    else
      self.date = nil
    end
  end
end
