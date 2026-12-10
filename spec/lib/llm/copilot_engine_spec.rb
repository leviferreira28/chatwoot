require 'rails_helper'

RSpec.describe Llm::CopilotEngine do
  it 'keeps plain OpenAI on the stock path' do
    expect(described_class.from_settings('api_key' => 'sk-1')).to be_stock_openai
    expect(described_class.from_settings('api_key' => 'sk-1', 'provider' => 'openai', 'api_base' => '', 'model' => '')).to be_stock_openai
    expect(described_class.from_settings('api_key' => 'sk-1', 'model' => 'gpt-5-mini')).not_to be_stock_openai
  end

  it 'fills the address and model of the chosen provider' do
    engine = described_class.from_settings('api_key' => 'gsk_1', 'provider' => 'groq')

    expect(engine.api_base).to eq('https://api.groq.com/openai/v1')
    expect(engine.chat_options).to eq(model: 'llama-3.3-70b-versatile', provider: :openai, assume_model_exists: true)
  end

  it 'gives Anthropic an answer size when none is set' do
    engine = described_class.from_settings('api_key' => 'sk-ant', 'provider' => 'anthropic', 'api_base' => 'https://proxy.local/')

    expect(engine.max_tokens).to eq(4096)
    expect(engine.api_base).to eq('https://proxy.local')
    expect(engine.chat_options[:provider]).to eq(:anthropic)
  end

  it 'checks a Gemini key with its own header' do
    stub_request(:get, 'https://generativelanguage.googleapis.com/v1beta/models')
      .with(headers: { 'x-goog-api-key' => 'AIza-bad' }).to_return(status: 400)

    expect(described_class.valid_key?('api_key' => 'AIza-bad', 'provider' => 'gemini')).to be(false)
  end

  it 'does not build an engine without a key' do
    expect(described_class.from_settings('provider' => 'xai')).to be_nil
  end
end
