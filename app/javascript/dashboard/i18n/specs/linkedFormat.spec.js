import { readdirSync, readFileSync } from 'fs';
import { resolve } from 'path';

// vue-i18n reads a bare "@" as a linked message and fails when the screen opens
// (e.g. an e-mail placeholder): write it as {'@'}
const LOCALES = ['pt_BR', 'en'];
const BARE_AT = /@(?!:|\.[a-z]+:)/;

const strings = (value, path = []) => {
  if (typeof value === 'string') return [[path.join('.'), value]];
  return Object.entries(value).flatMap(([key, item]) =>
    strings(item, [...path, key])
  );
};

describe('locale strings', () => {
  LOCALES.forEach(locale => {
    it(`has no bare @ in ${locale}`, () => {
      const folder = resolve(__dirname, `../locale/${locale}`);
      const offenders = readdirSync(folder)
        .filter(file => file.endsWith('.json'))
        .flatMap(file =>
          strings(JSON.parse(readFileSync(`${folder}/${file}`, 'utf8')))
            .filter(([, text]) => BARE_AT.test(text.replaceAll("{'@'}", '')))
            .map(([key]) => `${file}:${key}`)
        );
      expect(offenders).toEqual([]);
    });
  });
});
