# Accounts without a plan have every feature, so the quality audit is on for them too;
# accounts on a plan get it only when their plan includes it.
class EnableQualityAuditWithoutPlan < ActiveRecord::Migration[7.1]
  def up
    Account.where(kz_plan_id: nil).find_each do |account|
      account.enable_features!(:quality_audit)
    end
  end

  def down; end
end
