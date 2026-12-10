# The AI agent's log of a conversation: the n8n flow writes entries, agents read them
class Api::V1::Accounts::Conversations::AiLogsController < Api::V1::Accounts::Conversations::BaseController
  def index
    logs = @conversation.ai_logs.order(created_at: :desc).limit(200)
    render json: logs.map { |log| log.slice(:id, :kind, :title, :details, :created_at) }
  end

  def create
    log = @conversation.ai_logs.create!(
      account: Current.account, kind: params[:kind].presence || 'step', title: params.require(:title),
      details: params[:details].respond_to?(:to_unsafe_h) ? params[:details].to_unsafe_h : {}
    )
    render json: log.slice(:id, :kind, :title, :details, :created_at)
  end
end
