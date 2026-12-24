# kzsign

Serviço interno do KzChat para a **KzSign**: preenche os termos `.docx`
(`{{variáveis}}`), converte em PDF com o LibreOffice, põe a nota da assinatura no fim do
contrato (quando há espaço), junta o Relatório de Assinaturas (com o logo da KzSign e o QR Code
do validador do ITI, sem páginas em branco) e lacra o PDF com o certificado A1 da empresa
(PAdES B-T, com carimbo do tempo RFC 3161).

- Só na rede interna da stack, com a chave `KZSIGN_API_KEY` (criada pelo `deploy.sh`).
- Não guarda nada e não registra o corpo das requisições (dados de clientes e o certificado).
- Bibliotecas: pyHanko (MIT), pypdf (BSD), qrcode (BSD) com Pillow (MIT-CMU) para o QR Code;
  LibreOffice para a conversão. O logo do relatório fica em `assets/`.

## Testes

```sh
docker run --rm kznet/kzsign:<sha> python -m unittest discover -s test
```
