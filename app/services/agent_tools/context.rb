# Who calls an AI agent's tool and where: the account, the conversation (none in a test
# session of the Tools screen), the agent's name and role, and whether actions only pretend to run.
AgentTools::Context = Struct.new(:account, :conversation, :user, :agent, :agent_role, :simulate, :test_phone, keyword_init: true) do
  def state
    @state ||= if conversation
                 AgentConversationState.for_conversation(conversation)
               else
                 AgentConversationState.for_test(account, user)
               end
  end

  def setting
    @setting ||= AgentToolSetting.for(account)
  end

  def hubsoft_setting
    account.hubsoft_setting
  end

  def hubsoft_client
    @hubsoft_client ||= Hubsoft::Client.new(hubsoft_setting)
  end

  # The customer's phone: the one typed in a test session, otherwise the conversation contact's
  def phone
    test_phone.presence || conversation&.contact&.phone_number
  end

  def agent_name
    agent.presence || I18n.t('agent_tools.default_agent')
  end
end
