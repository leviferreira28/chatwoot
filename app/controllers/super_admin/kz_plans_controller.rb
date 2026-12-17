# Plans for the tenants (Super Admin › Planos): price, trial, limits of agents and channels
# by kind, the features included and how they show on the pricing page
class SuperAdmin::KzPlansController < SuperAdmin::ApplicationController
  before_action :fetch_plan, only: [:edit, :update, :destroy]

  def index
    @plans = KzPlan.ordered
    @accounts_by_plan = Account.where.not(kz_plan_id: nil).group(:kz_plan_id).count
  end

  def new
    @plan = KzPlan.new(trial_days: 7)
  end

  def edit; end

  def create
    @plan = KzPlan.new(plan_attributes)
    return redirect_to(super_admin_kz_plans_path, notice: I18n.t('super_admin.kz_plans.saved')) if @plan.save

    render_form(:new)
  end

  def update
    return redirect_to(super_admin_kz_plans_path, notice: I18n.t('super_admin.kz_plans.saved')) if @plan.update(plan_attributes)

    render_form(:edit)
  end

  def destroy
    if @plan.destroy
      redirect_to super_admin_kz_plans_path, notice: I18n.t('super_admin.kz_plans.deleted')
    else
      redirect_to super_admin_kz_plans_path, alert: I18n.t('super_admin.kz_plans.in_use')
    end
  end

  private

  def fetch_plan
    @plan = KzPlan.find(params[:id])
  end

  def render_form(template)
    flash.now[:alert] = @plan.errors.full_messages.to_sentence
    render template, status: :unprocessable_entity
  end

  def plan_params
    params.require(:kz_plan).permit(:name, :description, :price, :trial_days, :agents_limit, :visible, :highlighted, :position,
                                    inbox_limits: KzPlan::INBOX_LIMIT_KEYS, features: [])
  end

  # Price in reais and blank limits (no limit) as the form sends them
  def plan_attributes
    permitted = plan_params
    permitted.except(:price, :inbox_limits, :features).merge(
      price_cents: (permitted[:price].to_s.tr(',', '.').to_d * 100).round,
      agents_limit: permitted[:agents_limit].presence,
      inbox_limits: permitted[:inbox_limits].to_h.compact_blank.transform_values(&:to_i),
      features: Array(permitted[:features]).compact_blank
    )
  end
end
