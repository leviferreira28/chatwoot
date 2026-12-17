# The plans on the public pricing page and in the sign-up (KzPlan.listed); no sign-in needed
class Api::V1::KzPlansController < ActionController::API
  def index
    plans = KzPlan.listed.map do |plan|
      plan.slice(:id, :name, :description, :price_cents, :trial_days, :agents_limit, :highlighted)
          .merge(channels_limit: plan.inbox_limit('total'), inbox_limits: plan.inbox_limits)
    end
    render json: { plans: plans, signup_enabled: GlobalConfigService.account_signup_enabled? }
  end
end
