# == Schema Information
#
# Table name: call_logs
#
#  id               :bigint           not null, primary key
#  direction        :integer          not null
#  duration_seconds :integer          default(0), not null
#  phone            :string           not null
#  provider_call_id :string
#  recording_url    :string
#  started_at       :datetime         not null
#  status           :integer          not null
#  transcription    :text
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  account_id       :bigint           not null
#  contact_id       :bigint
#  conversation_id  :bigint
#  user_id          :bigint           not null
#
# Indexes
#
#  index_call_logs_on_account_id_and_started_at              (account_id,started_at)
#  index_call_logs_on_account_id_and_user_id_and_started_at  (account_id,user_id,started_at)
#

# A softphone call made or received by an agent, kept for the calls report
# whether or not the number belongs to a known contact.
class CallLog < ApplicationRecord
  belongs_to :account
  belongs_to :user
  belongs_to :contact, optional: true
  belongs_to :conversation, optional: true

  enum :direction, { inbound: 0, outbound: 1 }
  enum :status, { answered: 0, missed: 1 }

  validates :phone, presence: true
  validates :duration_seconds, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :started_at, presence: true
end
