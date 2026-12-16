# == Schema Information
#
# Table name: mcp_servers
#
#  id            :bigint           not null, primary key
#  auth_header   :string           default("Authorization"), not null
#  enabled       :boolean          default(TRUE), not null
#  enabled_tools :jsonb            not null
#  last_error    :string
#  name          :string           not null
#  synced_at     :datetime
#  tools         :jsonb            not null
#  url           :string           not null
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  account_id    :bigint           not null
#  credential_id :bigint
#
# Indexes
#
#  index_mcp_servers_on_account_id     (account_id)
#  index_mcp_servers_on_credential_id  (credential_id)
#

# An MCP server (Streamable HTTP) whose tools the agent's assistant may use, like an n8n
# workflow published with the MCP Server Trigger. Its key, if any, is one of the account's
# credentials. The tools list is read on sync; only the ones switched on reach the assistant.
class McpServer < ApplicationRecord
  belongs_to :account
  belongs_to :credential, optional: true

  validates :name, presence: true, length: { maximum: 80 }
  validates :url, presence: true, format: { with: %r{\Ahttps?://}i }
  validates :auth_header, presence: true, format: { with: /\A[A-Za-z0-9-]+\z/ }
  validate :credential_available

  scope :enabled, -> { where(enabled: true) }

  # The synced tools the administrator switched on
  def active_tools
    tools.select { |tool| enabled_tools.include?(tool['name']) }
  end

  private

  def credential_available
    return if credential_id.nil? || Credential.available_to(account).exists?(id: credential_id)

    errors.add(:credential, :invalid)
  end
end
