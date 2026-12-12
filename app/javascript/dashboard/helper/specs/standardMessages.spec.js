import { greetingPeriod, renderStandardMessage } from '../standardMessages';

describe('standardMessages', () => {
  it('picks the greeting by the hour', () => {
    expect(greetingPeriod(8)).toBe('MORNING');
    expect(greetingPeriod(13)).toBe('AFTERNOON');
    expect(greetingPeriod(19)).toBe('EVENING');
  });

  it('fills the placeholders with first names', () => {
    expect(
      renderStandardMessage(
        '{saudacao}, {nome_cliente}! Sou {nome_atendente}, da KzNet.',
        {
          greeting: 'Boa tarde',
          contactName: 'Maria Souza',
          agentName: 'Levi Ferreira',
        }
      )
    ).toBe('Boa tarde, Maria! Sou Levi, da KzNet.');
  });

  it('drops the name of a contact saved only by the number', () => {
    expect(
      renderStandardMessage('{saudacao}, {nome_cliente}!', {
        greeting: 'Bom dia',
        contactName: '+5575992511474',
        agentName: 'Levi',
      })
    ).toBe('Bom dia!');
  });

  it('fills the protocol of the conversation', () => {
    expect(
      renderStandardMessage('Seu protocolo é {protocolo}.', {
        greeting: 'Bom dia',
        contactName: 'Maria',
        agentName: 'Levi',
        protocol: '2026121200000042',
      })
    ).toBe('Seu protocolo é 2026121200000042.');
  });
});
