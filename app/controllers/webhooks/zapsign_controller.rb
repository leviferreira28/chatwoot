# ZapSign's events about the contracts sent from KzChat (Zapsign::SendContractService registers
# this address for each one), with the header only ZapSign has (Zapsign::Webhook)
class Webhooks::ZapsignController < ActionController::API
  def process_payload
    account = Account.find_by(id: params[:account_id])
    return head :unauthorized unless account && Zapsign::Webhook.valid?(account, request.headers['Authorization'])

    Zapsign::WebhookJob.perform_later(account.id, request.request_parameters.slice('event_type', 'token', 'status', 'signed_file'))
    head :ok
  end
end
