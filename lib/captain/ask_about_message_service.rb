# Answers an agent's question about one message of the conversation (what the customer
# means, how to answer it), with the recent conversation as context
class Captain::AskAboutMessageService < Captain::BaseTaskService
  CONTEXT_LIMIT = 40_000

  pattr_initialize [:account!, :conversation_display_id!, :message!, :question!]

  def perform
    make_api_call(
      feature: 'editor',
      messages: [
        { role: 'system', content: system_prompt },
        { role: 'user', content: "#{formatted_conversation}\n\nMensagem: #{message.content_for_llm}\n\nPergunta do atendente: #{question}" }
      ]
    )
  end

  private

  def event_name
    'ask_about_message'
  end

  def system_prompt
    <<~PROMPT
      You help a customer support agent of an internet provider. The agent points at one
      message of the conversation and asks a question about it. Answer in the language of
      the question, short and practical. Do not make up facts that are not in the conversation.
    PROMPT
  end

  def formatted_conversation
    LlmFormatter::ConversationLlmFormatter.new(conversation).format(token_limit: CONTEXT_LIMIT)
  end

  def use_account_openai_hook?
    true
  end
end
