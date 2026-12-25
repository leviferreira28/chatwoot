class Api::V1::Accounts::AgentsController < Api::V1::Accounts::BaseController
  before_action :fetch_agent, except: [:create, :index, :bulk_create]
  before_action :check_authorization

  def index
    @agents = agents
    @sip_usernames = sip_usernames
  end

  def create
    sip_extension.check! if sip_extension_typed?
    @agent = agent_builder.perform
    assign_permission_group if new_agent_params.key?(:permission_group_id)
    sip_extension.assign!(@agent) if sip_extension_typed?
    @sip_usernames = sip_usernames
  rescue AgentBuilder::LimitExceededError
    render_payment_required(I18n.t('kz_plans.errors.agents_limit'))
  end

  def update
    ActiveRecord::Base.transaction do
      @agent.update!(agent_params.slice(:name).compact)
      @agent.current_account_user.update!(account_user_params)
      sip_extension.assign!(@agent) if params.require(:agent).key?(:sip_username)
    end
    @sip_usernames = sip_usernames
  end

  def destroy
    @agent.current_account_user.destroy!
    delete_user_record(@agent)
    head :ok
  end

  def bulk_create
    emails = params[:emails]

    bulk_create_agents(emails)
    # This endpoint is used to bulk create agents during onboarding
    # onboarding_step key in present in Current account custom attributes, since this is a one time operation
    clear_onboarding_step
    head :ok
  rescue AgentBuilder::LimitExceededError
    render_payment_required(I18n.t('kz_plans.errors.agents_limit'))
  end

  private

  def check_authorization
    super(User)
  end

  def fetch_agent
    @agent = agents.find(params[:id])
  end

  def account_user_attributes
    [:role, :availability, :auto_offline, :permission_group_id]
  end

  # A blank group is kept, since it takes the agent out of the group (back to the defaults)
  def account_user_params
    attributes = agent_params.slice(*account_user_attributes).to_h
    attributes.compact.merge(attributes.slice('permission_group_id'))
  end

  # "Grupo de permissão" chosen when adding the agent
  def assign_permission_group
    Current.account.account_users.find_by!(user: @agent).update!(permission_group_id: new_agent_params[:permission_group_id])
  end

  def allowed_agent_params
    [:name, :email, :role, :availability, :auto_offline, :permission_group_id, :sip_username, :sip_password]
  end

  def agent_builder
    AgentBuilder.new(
      email: new_agent_params['email'],
      name: new_agent_params['name'],
      role: new_agent_params['role'],
      availability: new_agent_params['availability'],
      auto_offline: new_agent_params['auto_offline'],
      inviter: current_user,
      account: Current.account
    )
  end

  def sip_extension_typed?
    new_agent_params[:sip_username].present?
  end

  # The extension (softphone login) typed on the add/edit agent dialog or in the spreadsheet
  def sip_extension
    agent = params.require(:agent)
    Agents::SipExtensionService.new(account: Current.account, username: agent[:sip_username], password: agent[:sip_password])
  end

  # { user_id => SIP login } for the administrators' add/edit dialogs; agents don't get it
  def sip_usernames
    return {} unless Current.account_user&.administrator?

    AgentSipCredential.where(account: Current.account).pluck(:user_id, :sip_username).to_h
  end

  def agent_params
    params.require(:agent).permit(allowed_agent_params)
  end

  def new_agent_params
    params.require(:agent).permit(:email, :name, :role, :availability, :auto_offline, :permission_group_id, :sip_username, :sip_password)
  end

  def agents
    # A Super Admin in support access is not one of the account's agents
    @agents ||= Current.account.users.where(account_users: { support_expires_at: nil })
                       .order_by_full_name.includes(:account_users, { avatar_attachment: [:blob] })
  end

  def bulk_create_agents(emails)
    email_limit_error = nil

    Current.account.with_lock do
      raise AgentBuilder::LimitExceededError if emails.count > available_agent_count

      emails.each do |email|
        create_agent_from_email(email)
      rescue CustomExceptions::Account::EmailLimitExceeded => e
        email_limit_error = e
      end
    end

    raise email_limit_error if email_limit_error
  end

  def create_agent_from_email(email)
    builder = AgentBuilder.new(
      email: email,
      name: email.split('@').first,
      inviter: current_user,
      account: Current.account
    )
    builder.perform
  rescue ActiveRecord::RecordInvalid => e
    Rails.logger.info "[Agent#bulk_create] ignoring email #{email}, errors: #{e.record.errors}"
  end

  def clear_onboarding_step
    Current.account.custom_attributes.delete('onboarding_step')
    Current.account.save!
  end

  def available_agent_count
    Current.account.usage_limits[:agents] - Current.account.plan_agents_count
  end

  def delete_user_record(agent)
    DeleteObjectJob.perform_later(agent) if agent.reload.account_users.blank?
  end
end

Api::V1::Accounts::AgentsController.prepend_mod_with('Api::V1::Accounts::AgentsController')
