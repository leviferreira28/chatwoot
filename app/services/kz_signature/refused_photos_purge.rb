# Removes the photos the identity check refused (LGPD). From the team's private notes: all of
# them once the contract is no longer waiting for the customer (signed, canceled, expired...),
# or, while it waits, the notes older than the days set in Integração › KzSign; the note stays,
# saying when its photos were removed. From the contract: the refused photos still attached when
# it ends without being signed (a signed contract keeps them, as the team approved them).
class KzSignature::RefusedPhotosPurge
  pattr_initialize :request

  def perform
    I18n.with_locale(request.account.locale) { due_notes.includes(:attachments).find_each { |note| purge(note) } }
    purge_contract_photos unless waiting?
    keep(waiting? ? notes.where(created_at: limit..).ids : [])
  end

  private

  def notes
    request.account.messages.where(id: Array(request.identity_check['refused_notes']))
  end

  # All the notes once the contract ended; while it waits, the ones older than the days set
  def due_notes
    waiting? ? notes.where(created_at: ...limit) : notes
  end

  def limit
    @limit ||= keep_days.days.ago
  end

  def waiting?
    %w[pending signing].include?(request.status) && request.expires_at.future?
  end

  def keep_days
    KzSignatureSetting.for(request.account).refused_photos_days
  end

  def purge(note)
    note.attachments.each(&:destroy!)
    removed = I18n.t('kz_signature.identity_check.photos_removed', date: Time.current.in_time_zone('America/Bahia').strftime('%d/%m/%Y'))
    note.update!(content: "#{note.content}\n\n#{removed}")
  end

  def purge_contract_photos
    return if request.status == 'signed'

    request.identity_check['refused'].to_h.slice(*KzSignature::Photos::KINDS).each do |kind, blob_id|
      photo = request.public_send(kind)
      photo.purge if photo.attached? && photo.blob.id == blob_id
    end
  end

  # The notes whose photos are still within the days; a contract with none left (and, once it
  # ended, without refused photos) leaves the daily run
  def keep(ids)
    check = request.identity_check.except('refused_notes')
    check = check.except('refused') unless waiting?
    request.update!(identity_check: ids.any? ? check.merge('refused_notes' => ids) : check)
  end
end
