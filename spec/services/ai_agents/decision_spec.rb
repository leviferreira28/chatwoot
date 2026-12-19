require 'rails_helper'

RSpec.describe AiAgents::Decision do
  it 'reads the JSON even inside code fences or text' do
    decision = described_class.parse("```json\n{\"acao\": \"escalar\", \"resposta\": \"Já te passo.\", " \
                                     "\"motivo\": \"escalacao: sem sinal\", \"motivo_atendimento\": \"sem_conexao\"}\n```")

    expect(decision).to have_attributes(action: 'escalar', reply: 'Já te passo.', reason: 'escalacao: sem sinal',
                                        service_reason: 'sem_conexao')
  end

  it 'answers with plain text when there is no JSON, and with responder for an unknown action' do
    expect(described_class.parse('Olá! Como posso ajudar?')).to have_attributes(action: 'responder', reply: 'Olá! Como posso ajudar?')
    expect(described_class.parse('{"acao": "voar", "resposta": "oi"}')).to have_attributes(action: 'responder', reply: 'oi')
  end
end
