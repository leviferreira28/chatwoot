# Unlocks a suspended service "em confiança" for a few days and records who did it in the
# conversation, since it changes the customer's connection.
class Hubsoft::TrustUnlockService
  pattr_initialize [:client!, :user!, :service_id!, :days!, :conversation]

  def perform
    response = client.post('cliente/desbloqueio_confianca', { id_cliente_servico: service_id.to_s, dias_desbloqueio: days.to_s })
    message = response['msg'].presence || I18n.t('hubsoft.trust_unlock.done')
    record_activity(message) if conversation
    message
  end

  private

  def record_activity(message)
    conversation.messages.create!(
      account_id: conversation.account_id, inbox_id: conversation.inbox_id, message_type: :activity,
      content: I18n.t('hubsoft.trust_unlock.activity', agent: user.available_name, service: service_id, days: days, result: message)
    )
  end
end
