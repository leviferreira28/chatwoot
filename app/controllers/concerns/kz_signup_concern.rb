# KzNet: once plans are listed (Super Admin › Planos), the public sign-up asks for the company,
# CPF/CNPJ, mobile and plan (KzSignup::Request); an account added from the dashboard by a
# signed-in user, and any sign-up while no plan is listed, keeps Chatwoot's own sign-up
module KzSignupConcern
  extend ActiveSupport::Concern

  private

  def kz_signup_request
    @kz_signup_request ||= KzSignup::Request.new(params.permit(:account_name, :document, :phone, :kz_plan_id))
  end

  def kz_signup?
    return @kz_signup unless @kz_signup.nil?

    @kz_signup = current_user.nil? && params[:shopify_pending_install_token].blank? && KzPlan.listed.exists?
  end

  def validate_kz_signup
    return unless kz_signup?

    render_could_not_create_error(kz_signup_request.error) unless kz_signup_request.valid?
  end

  def finish_kz_signup
    kz_signup_request.finish(@account) if kz_signup? && @account
  end
end
