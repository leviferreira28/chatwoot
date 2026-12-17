import {
  fillExamples,
  formFrom,
  nextVariable,
  templateName,
  variablesOf,
} from '../templateForm';

describe('templateForm', () => {
  it('finds the variables, suggests the next one and fills the examples', () => {
    const text =
      'Olá {{1}}, sua fatura de {{2}} vence dia {{3}}. {{1}}, obrigado.';
    expect(variablesOf(text)).toEqual([1, 2, 3]);
    expect(nextVariable(text)).toBe('{{4}}');
    expect(nextVariable('')).toBe('{{1}}');
    expect(fillExamples(text, ['Maria', 'R$ 99,90'])).toBe(
      'Olá Maria, sua fatura de R$ 99,90 vence dia {{3}}. Maria, obrigado.'
    );
  });

  it('turns what was typed into a name Meta accepts', () => {
    expect(templateName('Aviso de Manutenção — Rede!')).toBe(
      'aviso_de_manutencao_rede'
    );
  });

  it('keeps only known fields from an AI draft', () => {
    const form = formFrom({
      name: 'Aviso Rede',
      category: 'marketing',
      header_format: 'GIF',
      body_examples: [1, 'x'],
      buttons: [{ type: 'QUICK_REPLY', text: 'Ok' }, { type: 'FLOW' }],
      notes: 'nota',
    });
    expect(form).toMatchObject({
      name: 'aviso_rede',
      category: 'MARKETING',
      header_format: 'NONE',
      body_examples: ['1', 'x'],
    });
    expect(form.buttons).toHaveLength(1);
    expect(form.notes).toBeUndefined();
  });
});
