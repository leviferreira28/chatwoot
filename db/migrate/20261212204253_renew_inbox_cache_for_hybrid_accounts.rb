# The inbox list the dashboards cache gained the hybrid transport flag after hybrid mode was
# already on, so the accounts using it renew that cache once
class RenewInboxCacheForHybridAccounts < ActiveRecord::Migration[7.1]
  def up
    account_ids = Channel::Whatsapp.where.not(hybrid_transport_inbox_id: nil).distinct.pluck(:account_id)
    Account.where(id: account_ids).find_each { |account| account.update_cache_key('inbox') }
  end

  def down
    # Nothing to undo: a renewed cache key only makes the dashboards fetch the inboxes again
  end
end
