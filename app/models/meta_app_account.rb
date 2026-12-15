# == Schema Information
#
# Table name: meta_app_accounts
#
#  id          :bigint           not null, primary key
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  account_id  :bigint           not null
#  meta_app_id :bigint           not null
#
# Indexes
#
#  index_meta_app_accounts_on_account_id                  (account_id)
#  index_meta_app_accounts_on_meta_app_id_and_account_id  (meta_app_id,account_id) UNIQUE
#

# An account allowed by the Super Admin to create official WhatsApp channels with a Meta app
class MetaAppAccount < ApplicationRecord
  belongs_to :meta_app
  belongs_to :account

  validates :account_id, uniqueness: { scope: :meta_app_id }
end
