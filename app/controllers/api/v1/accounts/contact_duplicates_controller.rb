# "Possíveis duplicados" (administrators): contacts saved with and without the ninth digit
# or with the same e-mail. A pair is merged through Actions::ContactMerges; all the ninth
# digit pairs at once here.
class Api::V1::Accounts::ContactDuplicatesController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?

  def index
    groups = Contacts::DuplicateFinder.new(account: Current.account).groups
    contact_ids = groups.flat_map { |group| group[:contacts].map(&:id) }
    conversation_counts = Current.account.conversations.where(contact_id: contact_ids).group(:contact_id).count
    render json: groups.map { |group| group_json(group, conversation_counts) }
  end

  def merge_ninth_digit
    merged = Contacts::NinthDigitMergeService.new(account: Current.account).perform
    render json: { merged: merged }
  end

  private

  def group_json(group, conversation_counts)
    {
      reason: group[:reason],
      contacts: group[:contacts].map do |contact|
        {
          id: contact.id, name: contact.name, phone_number: contact.phone_number, email: contact.email,
          thumbnail: contact.avatar_url, last_activity_at: contact.last_activity_at&.to_i,
          conversations_count: conversation_counts.fetch(contact.id, 0),
          whatsapp_form: Contacts::DuplicateFinder.whatsapp_form?(contact.phone_number)
        }
      end
    }
  end
end
