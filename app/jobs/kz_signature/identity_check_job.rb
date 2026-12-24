# Runs the AI identity check of a contract a moment after its photos are all in
# (KzSignature::Photos#check_identity_later)
class KzSignature::IdentityCheckJob < ApplicationJob
  queue_as :default

  def perform(request_id)
    request = KzSignatureRequest.find_by(id: request_id)
    KzSignature::IdentityCheck.new(request).perform if request
  end
end
