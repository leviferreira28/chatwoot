# Removes the photos the identity check refused from the team's private notes (LGPD): all of
# them once the contract is no longer waiting for the customer (signed, canceled, expired...),
# or, while it waits, the notes older than the days set in Integração › KzSign. The note stays,
# saying when its photos were removed; the contract's own photos are not touched.
class KzSignature::RefusedPhotosPurge
  pattr_initialize :request

  def perform
    notes = request.account.messages.where(id: note_ids)
    limit = keep_days.days.ago
    due = waiting? ? notes.where(created_at: ...limit) : notes
    I18n.with_locale(request.account.locale) { due.includes(:attachments).find_each { |note| purge(note) } }
    keep(waiting? ? notes.where(created_at: limit..).ids : [])
  end

  private

  # The notes whose photos are still within the days (none: the contract leaves the daily run)
  def keep(ids)
    check = request.identity_check.except('refused_notes')
    request.update!(identity_check: ids.any? ? check.merge('refused_notes' => ids) : check)
  end

  def note_ids
    Array(request.identity_check['refused_notes'])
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
end
