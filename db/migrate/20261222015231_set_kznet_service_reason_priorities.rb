# The priority each KzNet template reason starts with, given to the reasons of that name that
# have none yet; the others stay with none for the account to choose
class SetKznetServiceReasonPriorities < ActiveRecord::Migration[7.1]
  class Reason < ActiveRecord::Base
    self.table_name = 'service_reasons'
  end

  PRIORITIES = {
    2 => %w[sem_acesso rompimento_fibra drops_danificado bloqueio_financeiro desbloqueio_confianca cancelamento_contrato],
    1 => %w[internet_lenta outros_conexao tv_streaming mudanca_plano contratacao_plano],
    0 => %w[segunda_via envio_comprovantes reclamacao_fatura titulo_atraso]
  }.freeze

  def up
    PRIORITIES.each do |priority, names|
      Reason.where(name: names, priority: nil).update_all(priority: priority) # rubocop:disable Rails/SkipsModelValidations
    end
  end

  def down
    Reason.update_all(priority: nil) # rubocop:disable Rails/SkipsModelValidations
  end
end
