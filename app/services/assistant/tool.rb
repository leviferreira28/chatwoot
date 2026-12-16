# A tool the agent's assistant may use. Reading tools run as the model asks; action tools
# (action: true) only run after the agent clicks Confirmar.
Assistant::Tool = Struct.new(:name, :description, :parameters, :action, :handler, keyword_init: true) do
  def definition
    { name: name, description: description, parameters: parameters }
  end

  def call(arguments)
    handler.call(arguments.to_h.with_indifferent_access)
  end
end
