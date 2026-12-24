# KzSign: the kind of term (scm, combo or movel) a contract model is for when the AI agents'
# gerar_contrato generates a contract with the KzSign
class AddAiGroupToKzSignatureTemplates < ActiveRecord::Migration[7.1]
  def change
    add_column :kz_signature_templates, :ai_group, :string
  end
end
