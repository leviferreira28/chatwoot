class AiAgentPolicy < ApplicationPolicy
  def index?
    @account_user.administrator?
  end

  def create?
    @account_user.administrator?
  end

  def update?
    @account_user.administrator?
  end

  def destroy?
    @account_user.administrator?
  end

  def templates?
    @account_user.administrator?
  end

  def render_template?
    @account_user.administrator?
  end

  def template_merge?
    @account_user.administrator?
  end

  def model_usage?
    @account_user.administrator?
  end

  def preview?
    @account_user.administrator?
  end

  def test_model?
    @account_user.administrator?
  end

  def channels_update?
    @account_user.administrator?
  end

  def avatar?
    @account_user.administrator?
  end

  def destroy_avatar?
    @account_user.administrator?
  end
end
