require 'rails_helper'

# Same cases as the n8n "Code3" step, which this formatter ports
RSpec.describe AiAgents::ReplyFormatter do
  def parts_of(text)
    described_class.perform(text).parts
  end

  it 'puts the question in its own balloon, with the list that answers it' do
    text = 'Oi, Levi! Sou a Katia da KzNet 👋 Encontrei mais de um cadastro vinculado a esse número. Qual deles é o seu?' \
           "\n\n1. 👤 ANA BEATRIZ — CPF final 2585\n2. 👤 LEVI FERREIRA — CPF final 7540"

    expect(parts_of(text)).to eq(
      ["Oi, Levi!\nSou a Katia da KzNet 👋\nEncontrei mais de um cadastro vinculado a esse número.",
       "Qual deles é o seu?\n\n1. 👤 ANA BEATRIZ — CPF final 2585\n2. 👤 LEVI FERREIRA — CPF final 7540"]
    )
  end

  it 'opens a balloon for a section title and keeps abbreviations and values in the sentence' do
    expect(parts_of("📍 RUA DO CRUZEIRO, 151 — Fibra 400\n\n1. Vencimento: 11/12/2026 — Valor: R$ 50,00"))
      .to eq(["📍 RUA DO CRUZEIRO, 151 — Fibra 400\n\n1. Vencimento: 11/12/2026 — Valor: R$ 50,00"])
    expect(parts_of('**Pronto!** Enviei a fatura do Sr. Silva na Av. Brasil. O valor é R$ 99,90. Pagamento em 3 dias.'))
      .to eq(["*Pronto!* Enviei a fatura do Sr. Silva na Av. Brasil.\nO valor é R$ 99,90. Pagamento em 3 dias."])
  end

  it 'cleans markdown into WhatsApp text' do
    expect(parts_of('## Planos\nVeja em [site](https://kznet.com.br/planos).'))
      .to eq(["Planos\nVeja em site: https://kznet.com.br/planos."])
  end

  it 'keeps the # of a link and takes out only the markdown headings' do
    text = "## Contrato\nAssine aqui: https://kzchat.exemplo.com.br/assinar#AbC123 e me avise."

    expect(parts_of(text).join("\n")).to include('https://kzchat.exemplo.com.br/assinar#AbC123').and include('Contrato')
    expect(parts_of(text).join("\n")).not_to include('## ')
  end

  it 'gives each line of an italic sentence pair its own markers, as WhatsApp needs' do
    text = 'Qual período você prefere: _manhã_ ou _tarde_?' \
           "\n\n_A previsão é de até 48h após a confirmação. O agendamento será confirmado pela equipe._"

    expect(parts_of(text).last).to end_with("_A previsão é de até 48h após a confirmação._\n_O agendamento será confirmado pela equipe._")
    expect(parts_of(text).last).to include('_manhã_ ou _tarde_')
  end

  it 'sends a PIX code alone in its balloon' do
    pix = '00020126580014br.gov.bcb.pix0136123e4567e89b12d3a456426614174000'

    expect(parts_of("Segue o código:\n\n*#{pix}*\n\nQualquer coisa, me chame.")).to include(pix)
  end

  it 'flags an answer with more than six balloons' do
    text = Array.new(8) { |index| "Pergunta #{index}?" }.join("\n\n")

    expect(described_class.perform(text).too_many).to be(true)
  end
end
