# The body of HubSoft's prospect registration, built from what the agent collected: the
# agent sends the customer's data and the conditions, this class sets the account's CRM
# origin, turns the due day into HubSoft's id and writes the note for the kind of sale.
# HubSoft takes the plan, the value, the CEP and the house number as numbers: "R$ 144,99"
# goes as 144.99, and an address without number ("SN") goes as 0 with the note saying so.
# The birth date goes as aaaa-mm-dd: read as a PHP date, 26/01/1987 is month 26 and invalid.
class AgentTools::Hubsoft::ProspectBody
  NOT_INFORMED = 'Não informado'.freeze
  WITHOUT_NUMBER = 'Endereço sem número'.freeze

  pattr_initialize :data, :setting

  def perform
    customer.merge(personal).merge(address).merge(
      'servico' => { 'id_servico' => data['plano_id'].to_s.gsub(/\D/, ''), 'valor' => price },
      'id_crm' => setting.crm_id, 'id_vencimento' => setting.due_day_ids[data['dia_vencimento'].to_i].to_s,
      'observacao' => [note, (WITHOUT_NUMBER if house_number == '0')].compact_blank.join(' | ')
    )
  end

  private

  def customer
    document = data['cpf_cnpj'].to_s.gsub(/\D/, '')
    {
      'cpf_cnpj' => document, 'tipo_pessoa' => document.length == 14 || data['tipo_cadastro'] == 'pj' ? 'pj' : 'pf',
      'nome_razaosocial' => data['nome_cliente'], 'telefone' => data['telefone'].to_s.gsub(/\D/, ''), 'email' => data['email'].to_s
    }
  end

  def personal
    { 'rg' => data['rg'].to_s, 'rg_emissor' => data['rg_emissor'].to_s, 'data_nascimento' => birth_date,
      'nome_mae' => data['nome_mae'].to_s }
  end

  def address
    { 'cep' => data['cep'].to_s.gsub(/\D/, ''), 'endereco' => data['logradouro'], 'numero' => house_number, 'bairro' => data['bairro'],
      'referencia' => data['referencia'].presence || NOT_INFORMED }
  end

  def birth_date
    day, month, year = data['data_nascimento'].to_s.scan(/\d+/)
    return data['data_nascimento'].to_s unless year&.length == 4

    format('%<year>s-%<month>02d-%<day>02d', year: year, month: month.to_i, day: day.to_i)
  end

  def house_number
    data['numero'].to_s[/\d+/] || '0'
  end

  # "144.99", "144,99", "R$ 1.144,99" => "144.99" / "1144.99"
  def price
    text = data['plano_valor'].to_s.gsub(/[^\d.,]/, '')
    text = text.delete('.').tr(',', '.') if text.include?(',')
    format('%.2f', text.to_f)
  end

  def note
    case data['tipo_cadastro']
    when 'combo' then [data['periodo_instalacao'], portability].compact_blank.join(' | ')
    when 'movel_5g' then portability
    when 'pj' then [data['periodo_instalacao'], "IE: #{data['inscricao_estadual']}", "Responsável legal: #{data['responsavel_legal']}",
                    "CPF responsável: #{data['cpf_responsavel']}"].compact_blank.join(' | ')
    else data['periodo_instalacao'].to_s
    end
  end

  def portability
    ported = ActiveModel::Type::Boolean.new.cast(data['portabilidade'])
    number = ported ? data['numero_portabilidade'].presence || NOT_INFORMED : 'não se aplica'
    "Portabilidade: #{ported ? 'sim' : 'não'} | Número: #{number}"
  end
end
