# Sends the CPE restart to HubSoft away from the web request (HubSoft may take long to answer)
class Hubsoft::RebootCpeJob < ApplicationJob
  queue_as :default

  def perform(account, user, service_id, cpe_serial, conversation = nil)
    client = Hubsoft::Client.new(account.hubsoft_setting)
    Hubsoft::RebootCpeService.new(client: client, user: user, service_id: service_id, conversation: conversation).restart(cpe_serial)
  end
end
