# A contract still waiting for the customer (KzSign or ZapSign) can be canceled by who sent it
# and by the account's administrators (Current.account); the reason stays in the contract.
module KzContractCancel
  extend ActiveSupport::Concern

  def cancelable_by?(user)
    status == 'pending' && (sent_by_user_id == user.id || user.administrator?)
  end
end
