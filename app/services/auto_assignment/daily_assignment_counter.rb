# Counts how many conversations the inbox's automatic distribution handed to each agent
# today (in the inbox's time zone), for the "balanceado" and "por peso" modes.
class AutoAssignment::DailyAssignmentCounter
  KEY_TTL = 2.days

  pattr_initialize [:inbox!]

  def track(agent)
    ::Redis::Alfred.with do |connection|
      connection.hincrby(key, agent.id, 1)
      connection.expire(key, KEY_TTL.to_i)
    end
  end

  def counts(user_ids)
    return {} if user_ids.empty?

    values = ::Redis::Alfred.hmget(key, user_ids)
    user_ids.zip(values).to_h { |user_id, value| [user_id, value.to_i] }
  end

  private

  def key
    format(::Redis::Alfred::AUTO_ASSIGNMENT_DAILY_COUNT_KEY, inbox_id: inbox.id, day: today)
  end

  def today
    Time.current.in_time_zone(inbox.timezone).to_date.iso8601
  end
end
