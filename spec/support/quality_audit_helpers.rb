module QualityAuditHelpers
  # A resolved conversation whose last message was at last_message_at, with the given number of
  # public replies of each attendant ({ agent => replies })
  def audited_conversation(account, replies, last_message_at: 1.month.ago)
    inbox = create(:inbox, account: account)
    conversation = create(:conversation, account: account, inbox: inbox)
    create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :incoming, content: 'Minha internet caiu')
    replies.each do |agent, count|
      count.times do |index|
        create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :outgoing, sender: agent,
                         content: "Resposta #{index}")
      end
    end
    conversation.update!(status: :resolved, last_message_at: last_message_at)
    conversation
  end

  def audit_answer(classification: 'CONFORME', critical: false)
    criteria = ['Cordialidade', 'Clareza e escrita', 'Validação técnica'].map do |name|
      { 'criterio' => name, 'classificacao' => name == 'Validação técnica' ? 'N/A' : classification, 'justificativa' => 'ok' }
    end
    { 'falha_critica' => critical, 'falha_critica_descricao' => critical ? 'Alterou o plano sem confirmar a titularidade' : '',
      'criterios' => criteria, 'pontos_fortes' => ['Cordial'], 'pontos_melhoria' => [], 'recomendacao_acao' => 'Manter' }.to_json
  end

  def ready_quality_audit(account, **attributes)
    account.enable_features!(:quality_audit)
    credential = create(:credential, account: account, default_model: 'gpt-test')
    QualityAuditSetting.create!(account: account, credential_id: credential.id, **attributes)
  end
end

RSpec.configure do |config|
  config.include QualityAuditHelpers
end
