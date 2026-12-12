# Recurrence of the customer: the other conversations from the same phone number in the
# last days, so the agent sees at once a customer who keeps coming back. With a HubSoft
# customer selected, the phones of their registration count too (phones[]); with
# service_id, only the conversations marked with that HubSoft service count, for
# customers who call about different services.
class Api::V1::Accounts::Conversations::RecurrencesController < Api::V1::Accounts::Conversations::BaseController
  PERIODS = [8, 15, 30, 90].freeze
  DEFAULT_DAYS = 30
  LIST_LIMIT = 10
  BRAZIL_CODE = '55'.freeze
  MAX_CUSTOMER_PHONES = 5
  MIN_PHONE_DIGITS = 10
  SERVICE_ATTRIBUTE = 'hubsoft_servico_id'.freeze

  def show
    days = (params[:days].presence || DEFAULT_DAYS).to_i
    unless PERIODS.include?(days)
      return render_could_not_create_error(I18n.t('errors.conversation_tools.recurrence_days', periods: PERIODS.join(', ')))
    end

    conversations = recurring_conversations(days)
    render json: {
      days: days, count: conversations.count,
      payload: conversations.limit(LIST_LIMIT).includes(:inbox, :contact).map { |conversation| present(conversation) }
    }
  end

  private

  def recurring_conversations(days)
    conversations = Current.account.conversations.where(contact_id: same_phone_contact_ids, created_at: days.days.ago..)
                           .where.not(id: @conversation.id).reorder(created_at: :desc)
    service_id.present? ? conversations.where(service_attribute.eq(service_id)) : conversations
  end

  def service_id
    params[:service_id].to_s.delete('^0-9').presence
  end

  def service_attribute
    Arel::Nodes::InfixOperation.new('->>', Conversation.arel_table[:custom_attributes], Arel::Nodes.build_quoted(SERVICE_ATTRIBUTE))
  end

  # The same number can be saved with and without the mobile ninth digit
  def same_phone_contact_ids
    phones = [@conversation.contact&.phone_number, *customer_phones].compact_blank
    return [@conversation.contact_id] if phones.empty?

    variants = phones.flat_map { |phone| phone_variants(phone) }.uniq
    Current.account.contacts.where(phone_number: variants).pluck(:id) | [@conversation.contact_id]
  end

  # HubSoft keeps national numbers ("(75) 99251-1474"); contacts keep +55 and the number
  def customer_phones
    Array(params.permit(phones: [])[:phones]).first(MAX_CUSTOMER_PHONES).filter_map do |phone|
      digits = phone.to_s.delete('^0-9')
      next if digits.length < MIN_PHONE_DIGITS

      digits.length <= 11 ? "+#{BRAZIL_CODE}#{digits}" : "+#{digits}"
    end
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
      created_at: conversation.created_at.to_i, inbox_name: conversation.inbox&.name,
      phone: conversation.contact&.phone_number, service_id: conversation.custom_attributes&.dig(SERVICE_ATTRIBUTE)
    }
  end
end
