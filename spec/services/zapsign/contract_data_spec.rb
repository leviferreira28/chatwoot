require 'rails_helper'

RSpec.describe Zapsign::ContractData do
  def values(arguments, group)
    described_class.new(arguments, group).answers.to_h { |answer| [answer['variable'].delete('{}'), answer['value']] }
  end

  it 'picks the kind of term by modelo_termo, then by category' do
    expect(described_class.group_for('TERMO_COMBO_KZ_CONECTA', 'RESIDENCIAL_PF')).to eq('combo')
    expect(described_class.group_for('', 'KZMOVEL_AVULSO')).to eq('movel')
    expect(described_class.group_for(nil, 'EMPRESARIAL_PJ')).to eq('scm')
    expect(described_class.group_for('OUTRO', nil)).to be_nil
  end

  it 'fills an internet term as the n8n flow did: money in reais, lists with dots and yes/no' do
    result = values({ 'valor_mensal' => '119.9', 'valor_mensal_apos_promocao' => '', 'servicos_inclusos' => 'Wi-Fi 6, KzPlay; Suporte',
                      'beneficios' => ['Instalação grátis'], 'download_mbps' => 600, 'autoriza_mensagens_publicitarias' => 'true',
                      'descricao' => 'Fibra 600', 'quantidade_pontos_conexao' => 'null' }, 'scm')

    expect(result).to include('valor_mensal_contratado' => '119,90', 'valor_mensal_apos_promocao' => '', 'download_mbps' => '600',
                              'servicos_inclusos' => 'Wi-Fi 6 · KzPlay · Suporte', 'beneficios_inclusos' => 'Instalação grátis',
                              'autoriza_mensagens_publicitarias' => 'Sim', 'descricao_oferta' => 'Fibra 600',
                              'quantidade_pontos_conexao' => '')
    expect(result).not_to have_key('plano_movel')
  end

  it 'writes the loyalty benefit, the most fine and the chip replacement in reais too' do
    result = values({ 'valor_beneficio_fidelidade' => '500', 'multa_maxima_rescisao' => 'R$ 500', 'movel_reposicao_chip_valor' => '15.5' },
                    'combo')

    expect(result).to include('valor_beneficio_fidelidade' => '500,00', 'multa_maxima_rescisao' => '500,00', 'valor_reposicao_chip' => '15,50')
  end

  it 'fills the mobile part with its defaults' do
    combo = values({ 'movel_apps_ilimitados' => 'WhatsApp, Waze', 'movel_nome_plano' => '20GB', 'portabilidade_solicitada' => 'false' }, 'combo')
    mobile = values({ 'valor_mensal' => 'R$ 1.049,90', 'modalidade' => 'Fatura' }, 'movel')

    expect(combo).to include('apps_ilimitados_movel' => 'WhatsApp, Waze', 'plano_movel' => '20GB', 'modalidade_movel' => 'Controle',
                             'validade_ciclo_movel' => '30', 'portabilidade_solicitada' => 'Não')
    expect(mobile).to include('valor_recarga_mensal' => '1049,90', 'valor_primeira_recarga' => '1049,90', 'modalidade_movel' => 'Fatura')
    expect(mobile).not_to have_key('endereco_instalacao_cliente')
  end

  it 'writes the sale date in full' do
    expect(described_class.long_date(Date.new(2026, 12, 3))).to eq('3 de dezembro de 2026')
  end
end
