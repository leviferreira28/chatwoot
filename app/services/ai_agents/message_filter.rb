# The first active filter a customer message matches, or nil: then the message goes on to the
# AI agent. A filter limited to the first message, to some channels or to some phone numbers
# only matches there. Counts each match, so the screen shows filters that catch too much.
class AiAgents::MessageFilter
  # Letters or digits mean words; what is left (emoji, punctuation, spaces) is "only emoji"
  WORD = /[\p{L}\p{N}]/
  STICKER_TYPE = 'image/webp'.freeze
  MIN_PHONE_DIGITS = 8

  pattr_initialize [:message!, :first!]

  def perform
    filter = candidates.find { |candidate| matches?(candidate) }
    filter&.update!(hits: filter.hits + 1)
    filter
  end

  private

  def candidates
    filters = message.account.ai_agent_filters.active.ordered.to_a
    filters.select { |filter| applies_here?(filter) }
  end

  def applies_here?(filter)
    return false if filter.scope == 'first' && !first
    return false if filter.inbox_ids.any? && filter.inbox_ids.exclude?(message.inbox_id)

    filter.phones.empty? || filter.phones.any? { |test_phone| same_phone?(test_phone) }
  end

  # "77999990000" (area code and number) is the same as the contact's "+5577999990000"
  def same_phone?(test_phone)
    test_phone.length >= MIN_PHONE_DIGITS && phone.end_with?(test_phone)
  end

  def matches?(filter)
    case filter.match_type
    when 'exact' then text == filter.pattern
    when 'contains' then text.include?(filter.pattern)
    when 'starts_with' then text.start_with?(filter.pattern)
    when 'only_emoji' then only_emoji?
    when 'sticker' then sticker?
    end
  end

  def text
    @text ||= message.content.to_s.strip.downcase
  end

  def only_emoji?
    text.present? && !text.match?(WORD) && message.attachments.empty?
  end

  def sticker?
    text.empty? && message.attachments.any? { |attachment| attachment.image? && attachment.file.content_type == STICKER_TYPE }
  end

  def phone
    @phone ||= message.conversation.contact&.phone_number.to_s.gsub(/\D/, '')
  end
end
