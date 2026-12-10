# == Schema Information
#
# Table name: agent_sip_credentials
#
#  id           :bigint           not null, primary key
#  sip_password :text             not null
#  sip_username :string           not null
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  account_id   :bigint           not null
#  user_id      :bigint           not null
#
# Indexes
#
#  index_agent_sip_credentials_on_account_id_and_user_id  (account_id,user_id) UNIQUE
#  index_agent_sip_credentials_on_user_id                 (user_id)
#

# WebRTC extension login an agent uses for the in-dashboard softphone in one account.
class AgentSipCredential < ApplicationRecord
  belongs_to :account
  belongs_to :user

  encrypts :sip_password

  validates :sip_username, presence: true, length: { maximum: 120 }
  validates :sip_password, presence: true, length: { maximum: 255 }
  validates :user_id, uniqueness: { scope: :account_id }

  # The number colleagues dial. PBX logins often wrap it ("605967f5_100_wss" is
  # extension 100); a plain login is the extension itself.
  def extension
    sip_username[/(?:\A|_)(\d{2,6})(?:_|\z)/, 1] || sip_username
  end
end
