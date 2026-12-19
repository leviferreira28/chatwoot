# What the AI sends in a conversation: the reply to the customer in short balloons, like a
# person types, and private notes for the team. Every message carries the agent's name
# (content_attributes "ai_agent"), so the screen shows who answered and the reports can tell
# the AI from people.
class AiAgents::Outbox
  BALLOON_LIMIT = 350
  MAX_BALLOONS = 6

  pattr_initialize [:conversation!, :agent!]

  def reply(text)
    self.class.balloons(text).each { |balloon| create(balloon, private: false) }
  end

  def note(text)
    create(text, private: true)
  end

  # Paragraphs joined while they fit; a long paragraph is split by sentences; the rest of a
  # very long answer goes in the last balloon
  def self.balloons(text)
    paragraphs = text.to_s.split(/\n{2,}/).map(&:strip).compact_blank
    pieces = paragraphs.flat_map do |paragraph|
      paragraph.length > BALLOON_LIMIT ? join_up(paragraph.split(/(?<=[.!?])\s+/), ' ') : [paragraph]
    end
    chunks = join_up(pieces, "\n\n")
    chunks.first(MAX_BALLOONS - 1) + [chunks.drop(MAX_BALLOONS - 1).join("\n\n")].compact_blank
  end

  def self.join_up(pieces, separator)
    pieces.each_with_object([]) do |piece, list|
      joined = "#{list.last}#{separator}#{piece}"
      if list.any? && joined.length <= BALLOON_LIMIT
        list[-1] = joined
      else
        list << piece
      end
    end
  end

  private

  def create(content, private:)
    conversation.messages.create!(account: conversation.account, inbox: conversation.inbox, message_type: :outgoing,
                                  private: private, content: content,
                                  content_attributes: { 'ai_agent' => { 'id' => agent.id, 'name' => agent.name } })
  end
end
