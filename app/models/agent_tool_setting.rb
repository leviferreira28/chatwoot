# Settings of the AI agents' tools for one account: which tools are off and the numbers
# their fixed rules use. A missing value means the default, so a new account works as is.
class AgentToolSetting < ApplicationRecord
  include KzAuditable
  kz_audited screen: 'agent_tools', label: ->(_record) { I18n.t('agent_tools.audit_label') }

  # name => [default, allowed range]
  NUMBERS = {
    'tentativas_por_ferramenta' => [2, 1..5],
    'desbloqueio_dias' => [2, 1..30],
    'max_contratos' => [6, 1..20],
    'reinicios_por_atendimento' => [1, 0..5],
    'faturas_dias_atras' => [180, 30..730],
    'faturas_dias_a_frente' => [30, 0..120]
  }.freeze
  # A KzPlay package is recognised by these words in its name
  DEFAULT_KZPLAY_TERMS = %w[kzplay cdntv].freeze

  belongs_to :account

  validates :account_id, uniqueness: true
  validate :numbers_in_range
  validate :tools_known

  def self.for(account)
    find_or_initialize_by(account: account)
  end

  def number(name)
    default, = NUMBERS.fetch(name)
    config[name].presence&.to_i || default
  end

  def kzplay_terms
    terms = Array(config['kzplay_termos']).map { |term| term.to_s.strip.downcase }.compact_blank
    terms.presence || DEFAULT_KZPLAY_TERMS
  end

  def enabled?(tool_name)
    disabled_tools.exclude?(tool_name)
  end

  # Everything the settings screen shows, defaults included
  def config_with_defaults
    NUMBERS.keys.index_with { |name| number(name) }.merge('kzplay_termos' => kzplay_terms)
  end

  private

  def numbers_in_range
    NUMBERS.each do |name, (_default, range)|
      value = config[name]
      next if value.blank?
      next if value.to_s.match?(/\A\d+\z/) && range.cover?(value.to_i)

      errors.add(:config, I18n.t('agent_tools.errors.out_of_range', field: name, min: range.min, max: range.max))
    end
  end

  def tools_known
    unknown = disabled_tools - AgentTools::Registry.names
    errors.add(:disabled_tools, I18n.t('agent_tools.errors.unknown_tools', names: unknown.join(', '))) if unknown.any?
  end
end
