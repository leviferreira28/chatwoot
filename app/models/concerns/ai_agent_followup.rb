# "Retomar conversa parada" of an AI agent, as the n8n follow-up flow did: when the customer
# stops answering the agent, it picks the conversation up again (1st time after
# primeira_min without an answer, 2nd segunda_min after the 1st) and, still without an
# answer, closes it encerrar_min after the 2nd. Only between inicio and fim (hours, the
# company's time zone), and only for a conversation stopped less than MAX_SILENCE ago.
module AiAgentFollowup
  extend ActiveSupport::Concern

  FOLLOWUP_DEFAULTS = {
    'ativo' => false, 'primeira_min' => 30, 'segunda_min' => 30, 'encerrar_min' => 20, 'inicio' => 8, 'fim' => 19
  }.freeze
  FOLLOWUP_MINUTES = (5..720)
  # A conversation stopped longer than this (overnight included) is not picked up any more
  MAX_SILENCE = 13.hours

  included do
    before_validation :normalize_followup
    validate :valid_followup
  end

  def followup_settings
    FOLLOWUP_DEFAULTS.merge(followup.to_h.slice(*FOLLOWUP_DEFAULTS.keys))
  end

  def followup_on?
    followup_settings['ativo'] == true
  end

  # Whether the time is inside the hours it may pick conversations up
  def followup_hours?(time = Time.current)
    hour = time.in_time_zone(AiAgents::TurnInput::TIME_ZONE).hour
    hour >= followup_settings['inicio'] && hour < followup_settings['fim']
  end

  private

  def normalize_followup
    settings = followup_settings
    self.followup = settings.to_h do |key, value|
      [key, key == 'ativo' ? ActiveModel::Type::Boolean.new.cast(value) == true : value.to_i]
    end
  end

  def valid_followup
    settings = followup_settings
    minutes_ok = %w[primeira_min segunda_min encerrar_min].all? { |key| FOLLOWUP_MINUTES.cover?(settings[key]) }
    hours_ok = (0..23).cover?(settings['inicio']) && (1..24).cover?(settings['fim']) && settings['inicio'] < settings['fim']
    errors.add(:followup, :invalid) unless minutes_ok && hours_ok
  end
end
