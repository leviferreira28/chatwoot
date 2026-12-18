# The body of HubSoft's prospect registration, built from what the agent collected: the
# agent sends the customer's data and the conditions, this class sets the account's CRM
# origin, turns the due day into HubSoft's id and writes the note for the kind of sale.
class AgentTools::Hubsoft::ProspectBody
  NOT_INFORMED = 'Não informado'.freeze

  pattr_initialize :data, :setting

  def perform
    customer.merge(personal).merge(address).merge(
      'servico' => { 'id_servico' => data['plano_id'].to_s, 'valor' => data['plano_valor'].to_s },
      'id_crm' => setting.crm_id, 'id_vencimento' => setting.due_day_ids[data['dia_vencimento'].to_i].to_s, 'observacao' => note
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
    { 'rg' => data['rg'].to_s, 'rg_emissor' => data['rg_emissor'].to_s, 'data_nascimento' => data['data_nascimento'].to_s,
      'nome_mae' => data['nome_mae'].to_s }
  end

  def address
    { 'cep' => data['cep'].to_s.gsub(/\D/, ''), 'endereco' => data['logradouro'], 'numero' => data['numero'], 'bairro' => data['bairro'],
      'referencia' => data['referencia'].presence || NOT_INFORMED }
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
