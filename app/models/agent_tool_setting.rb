# Settings of the AI agents' tools for one account: which tools are off and the numbers
# their fixed rules use. A missing value means the default, so a new account works as is.
class AgentToolSetting < ApplicationRecord
  include KzAuditable
  include AgentToolSettingContracts
  kz_audited screen: 'agent_tools', label: ->(_record) { I18n.t('agent_tools.audit_label') }

  # name => [default, allowed range]
  NUMBERS = {
    'tentativas_por_ferramenta' => [2, 1..5],
    'desbloqueio_dias' => [2, 1..30],
    'max_contratos' => [6, 1..20],
    'reinicios_por_atendimento' => [1, 0..5],
    'faturas_dias_atras' => [180, 30..730],
    'faturas_dias_a_frente' => [30, 0..120],
    'viabilidade_raio' => [250, 50..2000],
    # Pause between the balloons of an AI reply, in milliseconds (±20%)
    'pausa_baloes_ms' => [1000, 300..6000],
    # Seconds the AI waits for more customer messages before answering them together
    'espera_juntar_segundos' => [8, 3..30],
    # Earlier messages of the conversation the AI reads in each turn
    'historico_mensagens' => [50, 10..100]
  }.freeze
  # A KzPlay package is recognised by these words in its name
  DEFAULT_KZPLAY_TERMS = %w[kzplay cdntv].freeze
  # The prospect registration: HubSoft's origin (CRM) id and, per due day, HubSoft's id
  PROSPECT_KEYS = %w[id_crm vencimentos].freeze

  encrypts :google_maps_api_key if Chatwoot.encryption_configured?

  belongs_to :account

  validates :account_id, uniqueness: true
  validate :numbers_in_range
  validate :crm_id_numeric
  validate :due_days_numeric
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

  def crm_id
    config['id_crm'].presence&.to_s
  end

  # { 5 => 9, 10 => 4 }: due day => HubSoft's id_vencimento
  def due_day_ids
    days = config['vencimentos']
    days.is_a?(Hash) ? days.to_h { |day, id| [day.to_i, id.to_i] } : {}
  end

  def enabled?(tool_name)
    disabled_tools.exclude?(tool_name)
  end

  # Everything the settings screen shows, defaults included
  def config_with_defaults
    NUMBERS.keys.index_with { |name| number(name) }.merge('kzplay_termos' => kzplay_terms, 'id_crm' => crm_id,
                                                          'vencimentos' => due_day_ids, 'contratos' => contract_models)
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

  def crm_id_numeric
    errors.add(:config, I18n.t('agent_tools.errors.crm_id')) if crm_id.present? && !crm_id.match?(/\A\d+\z/)
  end

  def due_days_numeric
    days = config['vencimentos']
    return if days.blank?
    return if days.is_a?(Hash) && days.all? { |day, id| day.to_s.match?(/\A\d{1,2}\z/) && id.to_s.match?(/\A\d+\z/) }

    errors.add(:config, I18n.t('agent_tools.errors.due_days'))
  end

  def tools_known
    unknown = disabled_tools - AgentTools::Registry.names
    errors.add(:disabled_tools, I18n.t('agent_tools.errors.unknown_tools', names: unknown.join(', '))) if unknown.any?
  end
end
