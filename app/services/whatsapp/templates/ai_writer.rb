# Writes a draft message template with the AI credential linked in Settings › IA ("Criar
# modelos de mensagem"), following Meta's rules, from what the administrator describes. With a
# rejected template and Meta's reason, it rewrites it to fix the reason. Returns the form
# fields; the administrator reviews them before sending to Meta.
class Whatsapp::Templates::AiWriter
  FEATURE = 'template_writer'.freeze
  FORM_KEYS = %w[name category header_format header_text header_example body body_examples footer buttons].freeze

  SYSTEM = <<~PROMPT.freeze
    Você escreve modelos de mensagem (templates) do WhatsApp Business para a KzNet, provedor de internet
    fibra na Bahia, em português do Brasil, para serem aprovados pela Meta.

    Regras da Meta que você sempre segue:
    - Categoria UTILITY só para mensagens ligadas a algo que o cliente já tem ou pediu (fatura, pagamento,
      manutenção, chamado, ordem de serviço, instalação, aviso da conta). Sem promoção, oferta ou convite
      a comprar. Qualquer conteúdo promocional é MARKETING.
    - Variáveis no formato {{1}}, {{2}}… em ordem, sem pular números, nunca no começo nem no fim do texto,
      nunca duas seguidas, e com um exemplo realista para cada uma (nome fictício, valor, data).
    - Texto claro e completo, que faça sentido sozinho; nada de links encurtados, nada de pedir senha ou dados
      sensíveis, sem excesso de emojis (no máximo 2) e sem letras maiúsculas gritando.
    - Corpo com até 1024 caracteres; cabeçalho e rodapé com até 60; texto de botão com até 25.
    - Botões possíveis: QUICK_REPLY (text), URL (text, url, url_example se a url tiver {{1}} no fim),
      PHONE_NUMBER (text, phone_number com DDI, ex. +5571999999999) e COPY_CODE (code, até 15 caracteres).
    - Nome do modelo: só letras minúsculas, números e _ (ex.: aviso_manutencao_rede).

    Responda SOMENTE com um objeto JSON, sem texto antes ou depois, com as chaves:
    name, category (UTILITY ou MARKETING), header_format (NONE ou TEXT), header_text, header_example,
    body, body_examples (lista com um exemplo por variável, na ordem), footer, buttons (lista) e
    notes (uma frase em português dizendo por que escolheu a categoria ou o que corrigiu).
  PROMPT

  class Error < StandardError; end

  pattr_initialize [:account!, :description!, :draft, :rejected_reason]

  def perform
    setting = account.ai_feature_settings.find_by(feature: FEATURE)
    raise Error, I18n.t('message_templates.errors.ai_not_linked') unless setting

    text = setting.with_reserve(Credentials::ChatCompletion::Error) do |credential, model|
      Credentials::ChatCompletion.new(credential: credential, model: model, system: SYSTEM, prompt: prompt).perform
    end
    parse(text)
  rescue Credentials::ChatCompletion::Error => e
    raise Error, I18n.t('message_templates.errors.ai_failed', error: e.message)
  end

  private

  def prompt
    parts = ["O que o modelo deve fazer: #{description.to_s.strip}"]
    parts << "Modelo atual (JSON): #{draft.to_json}" if draft.present?
    parts << "A Meta rejeitou este modelo pelo motivo: #{rejected_reason}. Reescreva para corrigir." if rejected_reason.present?
    parts.join("\n\n")
  end

  def parse(text)
    json = text[/\{.*\}/m]
    data = json ? JSON.parse(json) : nil
    raise Error, I18n.t('message_templates.errors.ai_format') unless data.is_a?(Hash)

    data.slice(*FORM_KEYS, 'notes')
  rescue JSON::ParserError
    raise Error, I18n.t('message_templates.errors.ai_format')
  end
end
