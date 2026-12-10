# Creates an unofficial WhatsApp inbox: an API inbox in Chatwoot plus its Evolution Go
# instance. The QR code is read afterwards from the inbox settings.
class EvolutionGo::InboxCreationService
  pattr_initialize [:account!, :name!]

  def perform
    ActiveRecord::Base.transaction do
      inbox = account.inboxes.create!(name: name, channel: Channel::Api.create!(account: account))
      connection = inbox.create_evolution_go_connection!(account: account)
      created = EvolutionGo::Client.new.create_instance(name: connection.instance_name, token: connection.instance_token)
      connection.update!(instance_id: created.dig('data', 'id'))
      inbox
    end
  end
end
