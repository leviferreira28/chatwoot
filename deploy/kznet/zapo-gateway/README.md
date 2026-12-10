# Gateway Zapo (KzChat)

Serviço HTTP em volta da biblioteca [zapo-js](https://github.com/vinikjkkj/zapo) (MIT), usado
pelo KzChat como terceiro motor do WhatsApp QR Code. Cada instância é uma sessão do WhatsApp Web;
as credenciais ficam no postgres da stack (tabelas `zapo_*` do banco `postgres`) e as sessões
voltam sozinhas quando o container reinicia.

Variáveis: `API_KEY` (chave do servidor, enviada no cabeçalho `apikey`), `DATABASE_URL` e `PORT`.

| Método | Caminho | O que faz |
| --- | --- | --- |
| GET | `/health` | Saúde (sem chave) |
| GET | `/instances` | Lista as instâncias |
| POST | `/instances` `{name}` | Cria uma instância, devolve `{id}` |
| DELETE | `/instances/:id` | Desconecta e apaga |
| POST | `/instances/:id/connect` `{webhook_url}` | Liga a sessão (gera QR se ainda não pareada) |
| GET | `/instances/:id/state` | `{status: connecting/qr/open/logged_out/stopped, qr, phone}` |
| POST | `/instances/:id/logout` | Sai do WhatsApp |
| POST | `/instances/:id/send/text` `{number, text}` | Envia texto, devolve `{id}` |
| POST | `/instances/:id/send/media` `{number, url, file_type, caption, filename}` | Baixa o arquivo da URL e envia |

Webhook (POST no `webhook_url`): `{event: "message"|"connected"|"disconnected", instance, data}`.
Mensagens trazem `{id, phone, from_me, push_name, text, media: {file_type, base64, mime_type, filename}}`.
Grupos, status e canais são ignorados.

Testes: `npm test`.
