# Accounts without a plan have no limits and every feature, so the Assinatura KzChat is on
# for them too; accounts on a plan get it only when their plan includes it.
class EnableKzSignatureWithoutPlan < ActiveRecord::Migration[7.1]
  def up
    Account.where(kz_plan_id: nil).find_each do |account|
      account.enable_features!(:kz_signature)
    end
  end

  def down; end
end
