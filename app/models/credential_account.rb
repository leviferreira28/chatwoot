# == Schema Information
#
# Table name: credential_accounts
#
#  id            :bigint           not null, primary key
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  account_id    :bigint           not null
#  credential_id :bigint           not null
#
# Indexes
#
#  index_credential_accounts_on_account_id                    (account_id)
#  index_credential_accounts_on_credential_id_and_account_id  (credential_id,account_id) UNIQUE
#

# An account allowed by the Super Admin to use a global credential
class CredentialAccount < ApplicationRecord
  belongs_to :credential
  belongs_to :account

  validates :account_id, uniqueness: { scope: :credential_id }
end
