# The contract models of the AI agents' gerar_contrato tool (Ferramentas › ZapSign): for
# each kind of term (internet SCM, Combo, Móvel), the ZapSign model it fills and the values
# that are the same in every contract of that model ({{versao_contrato_scm}} => "SCM-2024.12").
# The fixed values also start the fields of a manual send of the same model.
module AgentToolSettingContracts
  extend ActiveSupport::Concern

  CONTRACT_GROUPS = %w[scm combo movel].freeze
  # Who signs the contracts the AI generates (Ferramentas › Contratos)
  CONTRACT_SIGNERS = %w[zapsign kzsign].freeze

  included do
    validate :contract_models_shape
    validate :contract_signer_known
  end

  # The signers this account has working, in CONTRACT_SIGNERS order
  def contract_signers
    CONTRACT_SIGNERS.select do |signer|
      signer == 'zapsign' ? ::Zapsign::Client.for(account).present? : KzSignatureSetting.for(account).ready?
    end
  end

  # The one chosen, or the only one working (ZapSign first, as before the KzSign)
  def contract_signer
    chosen = config['assinador']
    contract_signers.include?(chosen) ? chosen : contract_signers.first
  end

  # { 'scm' => { 'modelo' => token, 'nome' => name, 'fixos' => { '{{var}}' => 'value' } } }
  def contract_models
    models = config['contratos']
    models.is_a?(Hash) ? models.slice(*CONTRACT_GROUPS) : {}
  end

  def contract_model(group)
    model = contract_models[group].to_h
    model['modelo'].present? ? model : nil
  end

  # The fixed values of the model with this token, from whichever kind of term uses it
  def contract_fixed_values(template_token)
    model = contract_models.values.find { |item| item.to_h['modelo'].present? && item['modelo'] == template_token }
    model.to_h['fixos'].to_h
  end

  private

  def contract_models_shape
    models = config['contratos']
    return if models.blank?
    return if models.is_a?(Hash) && (models.keys - CONTRACT_GROUPS).empty? && models.values.all? { |model| contract_model_valid?(model) }

    errors.add(:config, I18n.t('agent_tools.errors.contract_models'))
  end

  def contract_model_valid?(model)
    model.is_a?(Hash) && [model['modelo'], model['nome']].all? { |value| optional_text?(value) } && fixed_values_valid?(model['fixos'])
  end

  def contract_signer_known
    signer = config['assinador']
    errors.add(:config, I18n.t('agent_tools.errors.contract_signer')) if signer.present? && CONTRACT_SIGNERS.exclude?(signer)
  end

  def optional_text?(value)
    value.nil? || value.is_a?(String)
  end

  # { '{{variable}}' => 'text' }
  def fixed_values_valid?(fixed)
    return true if fixed.nil?

    fixed.is_a?(Hash) && fixed.all? { |variable, value| variable.to_s.present? && value.is_a?(String) }
  end
end
