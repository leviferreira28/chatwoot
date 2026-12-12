# Circuit breaker of a hybrid transport: after FAILURE_LIMIT failed sends within
# FAILURE_WINDOW the unofficial session is paused for PAUSE, and messages go out through
# the official API meanwhile. When the pause ends, the next message tries the session again:
# a confirmed send clears the failures, a new failure pauses it again.
class Whatsapp::HybridTransportBreaker
  FAILURE_LIMIT = 2
  FAILURE_WINDOW = 10.minutes
  PAUSE = 5.minutes

  pattr_initialize [:inbox!]

  def paused?
    Redis::Alfred.exists?(pause_key)
  end

  def record_failure
    failures = Redis::Alfred.incr(failures_key)
    Redis::Alfred.expire(failures_key, FAILURE_WINDOW.to_i) if failures == 1
    return if failures < FAILURE_LIMIT

    Rails.logger.warn "[WhatsApp hybrid] transport inbox=#{inbox.id} paused for #{PAUSE.inspect} after #{failures} failures"
    Redis::Alfred.setex(pause_key, 1, PAUSE)
    Redis::Alfred.delete(failures_key)
  end

  def record_success
    Redis::Alfred.delete(failures_key)
  end

  private

  def failures_key
    "HYBRID_TRANSPORT_FAILURES::#{inbox.id}"
  end

  def pause_key
    "HYBRID_TRANSPORT_PAUSED::#{inbox.id}"
  end
end
