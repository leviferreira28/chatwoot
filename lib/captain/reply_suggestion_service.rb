class Captain::ReplySuggestionService < Captain::BaseTaskService
  pattr_initialize [:account!, :conversation_display_id!, :user!]

  def perform
    make_api_call(
      feature: 'editor',
      messages: [
        { role: 'system', content: system_prompt },
        { role: 'user', content: formatted_conversation }
      ]
    )
  end

  private

  def system_prompt
    template = prompt_from_file('reply')
    [render_liquid_template(template, prompt_variables), custom_instructions].compact_blank.join("\n\n")
  end

  # Extra instructions the account saved for its copilot (tone, company, rules)
  def custom_instructions
    openai_hook&.settings&.dig('custom_prompt')
  end

  def prompt_variables
    {
      'channel_type' => conversation.inbox.channel_type,
      'language' => account.locale_english_name,
      'agent_name' => user.name,
      'agent_signature' => user.message_signature.presence
    }
  end

  def render_liquid_template(template_content, variables = {})
    Liquid::Template.parse(template_content).render(variables)
  end

  def formatted_conversation
    LlmFormatter::ConversationLlmFormatter.new(conversation).format(token_limit: TOKEN_LIMIT)
  end

  def event_name
    'reply_suggestion'
  end

  def use_account_openai_hook?
    true
  end
end

Captain::ReplySuggestionService.prepend_mod_with('Captain::ReplySuggestionService')
