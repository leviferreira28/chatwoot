require 'rails_helper'

RSpec.describe AiAgents::Decision do
  it 'reads the JSON even inside code fences or text' do
    decision = described_class.parse("```json\n{\"acao\": \"escalar\", \"resposta\": \"Já te passo.\", " \
                                     "\"motivo\": \"escalacao: sem sinal\", \"motivo_atendimento\": \"sem_conexao\"}\n```")

    expect(decision).to have_attributes(action: 'escalar', reply: 'Já te passo.', reason: 'escalacao: sem sinal',
                                        service_reason: 'sem_conexao')
  end

  it 'picks the reply with text when the model answers with more than one JSON' do
    text = '{"acao":"escalar","resposta":""} e {"acao":"responder","resposta":"Oi {com chaves} e \"aspas\""}'

    expect(described_class.parse(text)).to have_attributes(action: 'responder', reply: 'Oi {com chaves} e "aspas"', json_count: 2)
  end

  it 'unwraps an output object and skips an invalid one' do
    expect(described_class.parse('{"output":{"acao":"encerrar","resposta":"Tchau"}} {invalido}'))
      .to have_attributes(action: 'encerrar', reply: 'Tchau')
  end

  it "reads the record's opening and closing the agent writes when closing" do
    decision = described_class.parse('{"acao":"encerrar","resposta":"Até logo","registro_abertura":" Pediu a 2ª via. ",' \
                                     '"registro_fechamento":"Fatura enviada; resolvido."}')

    expect(decision).to have_attributes(record_opening: 'Pediu a 2ª via.', record_closing: 'Fatura enviada; resolvido.')
  end

  it 'sends plain text as it is, decoding a JSON-encoded string' do
    expect(described_class.parse('Olá! Como posso ajudar?')).to have_attributes(action: 'responder', reply: 'Olá! Como posso ajudar?')
    expect(described_class.parse('"Boa tarde!\n\nSobre planos..."').reply).to eq("Boa tarde!\n\nSobre planos...")
  end

  it 'turns an unknown action into a reply, and an empty reply into the default question' do
    expect(described_class.parse('{"acao": "voar", "resposta": "oi"}')).to have_attributes(action: 'responder', reply: 'oi')
    expect(described_class.parse('{"acao": "responder"}').reply).to eq(described_class::DEFAULT_REPLY)
  end

  it 'marks an answer too long to be real' do
    expect(described_class.parse({ acao: 'responder', resposta: 'x' * 6001 }.to_json)).to be_anomalous
  end
end
