# Conversation actions of the agent's assistant, all confirmed by the agent first: send a
# message to the customer, schedule a return, add a label, move to a team. They act as the
# agent, like the buttons of the conversation.
class Assistant::Tools::Conversation
  include Assistant::Tools::Schema

  TIME_ZONE = Api::V1::Accounts::AppointmentsController::DEFAULT_TIME_ZONE

  pattr_initialize [:user!, :conversation]

  def tools
    return [] unless conversation

    [
      tool('send_message', 'Envia uma mensagem ao cliente nesta conversa.',
           object({ text: string('Texto da mensagem') }, required: ['text']), :send_message),
      tool('schedule_return', 'Agenda um retorno ao cliente (lembrete para o atendente) nesta conversa.',
           object({ due_at: string('Data e hora, AAAA-MM-DD HH:MM, no horário de Brasília'), note: string('O que fazer no retorno') },
                  required: %w[due_at note]), :schedule_return),
      tool('add_label', 'Adiciona uma etiqueta existente à conversa.',
           object({ label: string('Nome da etiqueta') }, required: ['label']), :add_label),
      tool('assign_team', 'Transfere a conversa para um time.',
           object({ team: string('Nome do time') }, required: ['team']), :assign_team)
    ]
  end

  def send_text(text)
    Messages::MessageBuilder.new(user, conversation, { content: text.to_s.strip, private: false }).perform
  end

  private

  def tool(name, description, parameters, handler)
    Assistant::Tool.new(name: name, description: description, parameters: parameters, action: true, handler: method(handler))
  end

  def account
    conversation.account
  end

  def send_message(arguments)
    raise Assistant::Toolbox::Error, I18n.t('assistant.errors.empty_message') if arguments[:text].blank?

    send_text(arguments[:text])
    I18n.t('assistant.results.message_sent')
  end

  def schedule_return(arguments)
    due_at = ActiveSupport::TimeZone[TIME_ZONE].parse(arguments[:due_at].to_s)
    raise Assistant::Toolbox::Error, I18n.t('assistant.errors.invalid_time') if due_at.nil? || due_at.past?

    note = arguments[:note].to_s.strip
    account.appointments.create!(user: user, created_by: user, contact: conversation.contact, conversation: conversation, due_at: due_at,
                                 description: note)
    record_schedule_activity(due_at, note)
    I18n.t('assistant.results.return_scheduled', time: due_at.strftime('%d/%m %H:%M'))
  end

  def record_schedule_activity(due_at, note)
    content = I18n.t('conversations.callback.scheduled', agent: user.available_name, time: due_at.strftime('%d/%m %H:%M'), note: note)
    conversation.messages.create!(account_id: account.id, inbox_id: conversation.inbox_id, message_type: :activity, content: content)
  end

  def add_label(arguments)
    label = account.labels.find_by(Label.arel_table[:title].lower.eq(arguments[:label].to_s.strip.downcase))
    raise Assistant::Toolbox::Error, I18n.t('assistant.errors.label_not_found') if label.nil?

    conversation.add_labels([label.title])
    I18n.t('assistant.results.label_added', label: label.title)
  end

  def assign_team(arguments)
    team = account.teams.find_by(Team.arel_table[:name].lower.eq(arguments[:team].to_s.strip.downcase))
    raise Assistant::Toolbox::Error, I18n.t('assistant.errors.team_not_found') if team.nil?

    conversation.update!(team: team)
    I18n.t('assistant.results.team_assigned', team: team.name)
  end
end
