# The tenant's plan (Super Admin › Contas › Plano): the agents and channels it allows, which
# the dashboard enforces when creating them, and the features it includes
module AccountKzPlan
  extend ActiveSupport::Concern

  included do
    belongs_to :kz_plan, optional: true
  end

  # A new inbox of this channel type would go over the plan's total or its kind's limit
  def inbox_limit_reached?(channel_type)
    return false unless kz_plan

    total = kz_plan.inbox_limit('total')
    return true if total && inboxes.count >= total

    kind = KzPlan.inbox_kind(channel_type)
    limit = kind && kz_plan.inbox_limit(kind)
    limit.present? && inboxes.where(channel_type: KzPlan::INBOX_KINDS[kind]).count >= limit
  end

  # Members who count against the plan: not a Super Admin in support access
  def plan_agents_count
    account_users.without_support.count
  end

  # Puts the account on the plan: the features it includes are on, the other plan features off
  def apply_kz_plan!(plan)
    self.kz_plan = plan
    selectable = KzPlan.selectable_features.pluck('name')
    disable_features(*(selectable - plan.features))
    enable_features(*plan.features)
    save!
  end
end
