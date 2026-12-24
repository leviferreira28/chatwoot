# Removes the refused photos from the team's notes (KzSignature::RefusedPhotosPurge): of one
# contract right after it is signed or canceled, or, once a day, of every contract that has some
class KzSignature::RefusedPhotosPurgeJob < ApplicationJob
  queue_as :scheduled_jobs

  def perform(request_id = nil)
    requests = request_id ? KzSignatureRequest.where(id: request_id) : KzSignatureRequest.with_refused_photos
    requests.find_each { |request| KzSignature::RefusedPhotosPurge.new(request).perform }
  end
end
