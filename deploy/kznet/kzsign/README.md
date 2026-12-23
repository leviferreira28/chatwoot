# kzsign

Serviço interno do KzChat para a **Assinatura KzChat**: preenche os termos `.docx`
(`{{variáveis}}`), converte em PDF com o LibreOffice, junta a página de auditoria e lacra o
PDF com o certificado A1 da empresa (PAdES B-T, com carimbo do tempo RFC 3161).

- Só na rede interna da stack, com a chave `KZSIGN_API_KEY` (criada pelo `deploy.sh`).
- Não guarda nada e não registra o corpo das requisições (dados de clientes e o certificado).
- Bibliotecas: pyHanko (MIT) e pypdf (BSD); LibreOffice para a conversão.

## Testes

```sh
docker run --rm kznet/kzsign:<sha> python -m unittest discover -s test
```
