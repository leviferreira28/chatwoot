json.payload do
  json.array! @servers do |server|
    json.partial! 'api/v1/whatsapp_qr_servers/server', server: server
  end
end
