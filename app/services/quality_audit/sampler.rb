# Draws the conversations of the month to audit: resolved ones whose last message falls in the
# month, for each attendant with at least min_replies replies in them (the excluded attendants
# are left out, their replies stay as context), up to sample_size per attendant. The draw is
# fixed for the month, so a new run audits the same conversations.
class QualityAudit::Sampler
  pattr_initialize [:run!, :setting!, :period!]

  def perform
    rows = eligible.group_by { |(_conversation_id, user_id)| user_id }.flat_map do |user_id, pairs|
      drawn(user_id, pairs.map(&:first)).map { |conversation_id| row(conversation_id, user_id, pairs.size) }
    end
    QualityAuditItem.transaction do
      with_teams(rows).each { |attributes| run.items.create!(attributes) }
      run.update!(items_count: rows.size)
    end
  end

  private

  # [conversation_id, user_id] pairs where the attendant replied at least min_replies times
  def eligible
    replies = run.account.messages.where(conversation_id: conversations.select(:id), message_type: :outgoing,
                                         private: false, sender_type: 'User')
    replies = replies.where.not(sender_id: setting.excluded_user_ids) if setting.excluded_user_ids.any?
    # Message orders by created_at by default, which a GROUP BY can't carry
    replies.reorder(nil).group(:conversation_id, :sender_id)
           .having(Message.arel_table[:id].count.gteq(setting.min_replies)).count.keys
  end

  def conversations
    run.account.conversations.resolved.where(last_message_at: period.window)
  end

  def drawn(user_id, conversation_ids)
    conversation_ids.sort_by { |id| Digest::MD5.hexdigest("#{user_id}:#{id}:#{period.seed}") }.first(setting.sample_size)
  end

  def row(conversation_id, user_id, total)
    { account_id: run.account_id, conversation_id: conversation_id, user_id: user_id, total_in_period: total }
  end

  # The conversation's team; one without a team gets the attendant's most frequent one
  def with_teams(rows)
    teams = run.account.conversations.where(id: rows.pluck(:conversation_id)).pluck(:id, :team_id).to_h
    rows.each { |row| row[:team_id] = teams[row[:conversation_id]] }
    usual = usual_teams(rows)
    rows.each { |row| row[:team_id] ||= usual[row[:user_id]] }
  end

  # { user_id => the team most of the attendant's drawn conversations have }
  def usual_teams(rows)
    by_user = rows.select { |row| row[:team_id] }.group_by { |row| row[:user_id] }
    by_user.transform_values { |list| list.pluck(:team_id).tally.max_by(&:last).first }
  end
end
