# "Grupos de permissão" (administrators): the groups, what each may do and who is in it. An
# agent is in one group at most; putting them in a group takes them out of the previous one.
class Api::V1::Accounts::PermissionGroupsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?
  before_action :fetch_group, only: [:update, :destroy]

  def index
    groups = Current.account.permission_groups.order(:name)
    members = Current.account.account_users.where(permission_group_id: groups.select(:id)).pluck(:permission_group_id, :user_id)
    render json: { payload: groups.map { |group| present(group, members) } }
  end

  def create
    group = Current.account.permission_groups.new
    save_group(group)
  end

  def update
    save_group(@group)
  end

  def destroy
    @group.destroy!
    head :ok
  end

  private

  def fetch_group
    @group = Current.account.permission_groups.find(params[:id])
  end

  def save_group(group)
    ActiveRecord::Base.transaction do
      group.update!(name: params.require(:name), permissions: Array(params[:permissions]).map(&:to_s).uniq,
                    report_keys: Array(params[:report_keys]).map(&:to_s).uniq)
      assign_members(group) if params.key?(:user_ids)
    end
    members = Current.account.account_users.where(permission_group: group).pluck(:permission_group_id, :user_id)
    render json: present(group, members)
  end

  def assign_members(group)
    user_ids = Array(params[:user_ids]).map(&:to_i)
    Current.account.account_users.where(permission_group: group).where.not(user_id: user_ids).find_each do |account_user|
      account_user.update!(permission_group: nil)
    end
    Current.account.account_users.agent.where(user_id: user_ids).find_each do |account_user|
      account_user.update!(permission_group: group)
    end
  end

  def present(group, members)
    { id: group.id, name: group.name, permissions: group.permissions, report_keys: group.report_keys,
      user_ids: members.filter_map { |group_id, user_id| user_id if group_id == group.id } }
  end
end
