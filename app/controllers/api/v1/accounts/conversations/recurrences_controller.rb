# Recurrence of the customer: the other conversations from the same phone number in the
# last days, so the agent sees at once a customer who keeps coming back.
class Api::V1::Accounts::Conversations::RecurrencesController < Api::V1::Accounts::Conversations::BaseController
  PERIODS = [8, 15, 30, 90].freeze
  DEFAULT_DAYS = 30
  LIST_LIMIT = 10
  BRAZIL_CODE = '55'.freeze

  def show
    days = (params[:days].presence || DEFAULT_DAYS).to_i
    unless PERIODS.include?(days)
      return render_could_not_create_error(I18n.t('errors.conversation_tools.recurrence_days', periods: PERIODS.join(', ')))
    end

    conversations = recurring_conversations(days)
    render json: {
      days: days, count: conversations.count,
      payload: conversations.limit(LIST_LIMIT).includes(:inbox).map { |conversation| present(conversation) }
    }
  end

  private

  def recurring_conversations(days)
    Current.account.conversations.where(contact_id: same_phone_contact_ids, created_at: days.days.ago..)
           .where.not(id: @conversation.id).reorder(created_at: :desc)
  end

  # The same number can be saved with and without the mobile ninth digit
  def same_phone_contact_ids
    phone = @conversation.contact&.phone_number
    return [@conversation.contact_id] if phone.blank?

    Current.account.contacts.where(phone_number: phone_variants(phone)).pluck(:id) | [@conversation.contact_id]
  end

  def phone_variants(phone)
    digits = phone.delete('^0-9')
    return [phone] unless digits.start_with?(BRAZIL_CODE)

    national = digits.delete_prefix(BRAZIL_CODE)
    variants = [national]
    variants << (national[0, 2] + national[3..]) if national.length == 11 && national[2] == '9'
    variants << "#{national[0, 2]}9#{national[2..]}" if national.length == 10 && national[2].to_i >= 6
    variants.map { |number| "+#{BRAZIL_CODE}#{number}" }
  end

  def present(conversation)
    {
      display_id: conversation.display_id, status: conversation.status,
      created_at: conversation.created_at.to_i, inbox_name: conversation.inbox&.name
    }
  end
end
