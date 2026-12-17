# The KzChat public sign-up (Cadastro): company, CPF/CNPJ, mobile and the plan picked on the
# pricing page. Checked before the account is created, then puts the new account on the plan
# with its free trial.
class KzSignup::Request
  PHONE = /\A\d{10,13}\z/

  attr_reader :error

  def initialize(params)
    @params = params
  end

  def valid?
    @error = first_error
    @error.nil?
  end

  def plan
    @plan ||= KzPlan.listed.find_by(id: @params[:kz_plan_id])
  end

  def finish(account)
    account.apply_kz_plan!(plan) if plan
    account.custom_attributes.merge!('document' => document, 'phone' => phone)
    account.trial_ends_at = plan.trial_days.days.from_now if plan&.trial_days&.positive?
    account.save!
  end

  private

  def first_error
    return I18n.t('kz_signup.errors.company') if company.blank?
    return I18n.t('kz_signup.errors.document') unless BrazilianDocument.valid?(document)
    return I18n.t('kz_signup.errors.phone') unless phone.match?(PHONE)

    I18n.t('kz_signup.errors.plan') if plan.nil?
  end

  def company
    @params[:account_name].to_s.strip
  end

  def document
    BrazilianDocument.digits(@params[:document])
  end

  def phone
    @params[:phone].to_s.gsub(/\D/, '')
  end
end
