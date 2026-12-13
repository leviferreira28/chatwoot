# Merges every pair of contacts saved with and without the ninth digit, keeping the one whose
# number is in the form WhatsApp uses, with its conversations, notes and channels. Up to
# Contacts::DuplicateFinder::MAX_GROUPS groups per run.
class Contacts::NinthDigitMergeService
  pattr_initialize [:account!]

  def perform
    Contacts::DuplicateFinder.new(account: account).ninth_digit_groups.sum do |ids|
      contacts = account.contacts.where(id: ids).order(:id).to_a
      base = contacts.find { |contact| Contacts::DuplicateFinder.whatsapp_form?(contact.phone_number) } || contacts.first
      (contacts - [base]).each { |mergee| merge(base, mergee) }
      1
    end
  end

  private

  def merge(base, mergee)
    AuditEntry.record!(action: 'merge', screen: 'contact', details: { 'merged' => [mergee.name, base.name] },
                       target: { record: base, label: "#{base.name} #{base.phone_number}", account_id: account.id })
    ContactMergeAction.new(account: account, base_contact: base, mergee_contact: mergee).perform
  end
end
