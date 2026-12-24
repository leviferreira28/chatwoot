# KzSign: the identity document the signer says they have (cnh, cin, rg or digital), which
# decides the sides of it the page asks for
class AddDocumentTypeToKzSignatureRequests < ActiveRecord::Migration[7.1]
  def change
    add_column :kz_signature_requests, :document_type, :string
  end
end
