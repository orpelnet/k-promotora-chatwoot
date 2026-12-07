class Api::V1::Accounts::KPromotoraWorkspaceController < Api::V1::Accounts::KPromotoraCommandsController
  def index
    render json: client.index(params[:resource], params[:id])
  end

  def search
    render json: client.search(params[:resource], native_params)
  end

  def prepare
    render json: client.prepare(native_params)
  end

  private

  def native_params
    input = params.require(:native_input)
    raise KPromotora::Client::InvalidFilter unless input.is_a?(ActionController::Parameters)

    input.permit(
      :id, :action, :target, :reason, :after, :query, :state, :product, :status, :origin,
      input: [:version, :baseContentHash, :requestId, :confirm, :action, :revision, :paused, :minutes,
              :remoteId, :conversationId, :consentMessageId, :consentConfirmed, :adapter, :contractReference,
              :evidenceReference, :observedAt, :expiresAt,
              { brief: [:product, :name, :region, :regionCode, :destination, :title, :copy, :daily, :total, :start, :end, :format,
                        :assetId, :currency,
                        { claims: [], disclaimers: [], source: [:active, :reference, :supplier, :observedAt, :expiresAt, { facts: [] }] }],
                settings: {}, fields: [:nome, :telefone, :matricula, :email,
                                       { endereco: [:cep, :rua, :numero, :complemento, :bairro, :cidade, :estado],
                                         dadosBancarios: %i[codigoBanco agencia conta digitoConta formaCredito chavePix tipoChavePixId] }] }]
    ).to_h
  end

  def client
    @client ||= KPromotora::WorkspaceClient.new(account: Current.account, user: Current.user)
  end
end
