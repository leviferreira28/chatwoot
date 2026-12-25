# Every tool the AI agents may use, in the order the Tools screen lists them
module AgentTools::Registry
  module_function

  def tools
    [
      AgentTools::Hubsoft::ObterClienteTelefone, AgentTools::Hubsoft::ObterClienteCpfCnpj, AgentTools::Hubsoft::SelecionarContrato,
      AgentTools::Hubsoft::ListarFaturasCliente, AgentTools::Hubsoft::EnviarFaturaCliente, AgentTools::Hubsoft::DesbloqueioConfianca,
      AgentTools::Hubsoft::ReiniciarCpe, AgentTools::Hubsoft::EnviarLoginKzplay, AgentTools::Hubsoft::DiagnosticoConexao,
      AgentTools::Kzchat::PedirLocalizacao, AgentTools::Hubsoft::ViabilidadeInstalacaoEndereco, AgentTools::Hubsoft::ViabilidadeInstalacaoCoordenadas,
      AgentTools::Hubsoft::CadastroProspect, AgentTools::Zapsign::GerarContrato, AgentTools::Kzchat::ConsultarBaseConhecimento
    ]
  end

  def names
    tools.map(&:tool_name)
  end

  def find(name)
    tools.find { |tool| tool.tool_name == name.to_s }
  end

  def catalog(account, setting)
    tools.map do |tool|
      { name: tool.tool_name, integration: tool::INTEGRATION, changes_data: tool.changes_data?, description: tool.description,
        rules: tool.rules, parameters: tool::PARAMETERS, enabled: setting.enabled?(tool.tool_name), available: tool.available?(account) }
    end
  end
end
