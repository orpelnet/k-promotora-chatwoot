class Api::V1::Accounts::KPromotoraWorkspaceController < Api::V1::Accounts::KPromotoraCommandsController
  NATIVE_QUERY_FIELDS = %i[id action target reason after query state product status origin days namespace partner].freeze
  NATIVE_INPUT_FIELDS = [:token, :tenantId, :version, :baseContentHash, :requestId, :confirm, :action, :revision, :paused, :minutes,
                         :remoteId, :conversationId, :consentMessageId, :consentConfirmed, :adapter, :contractReference,
                         :evidenceReference, :observedAt, :expiresAt, :digest, :reviewed, :plannedAt, :reference,
                         :days, :evidenceHash, :optimizationId, :suggestionIndex,
                         :uploadId, :assetId, :checksum, :packageHash, :sourceReference, :rightsConfirmed, :visualReviewed, :commercialReviewed,
                         {
                           content: [:name, :product, :kind, :destination, :caption,
                                     { mediaIds: [], source: [:reference, :observedAt, :expiresAt] }],
                           campaign: [:name, :inboxId, :channel, :product, :purpose, :text, :subject, { contactIds: [] }],
                           brief: [:product, :name, :region, :regionCode, :destination, :title, :copy, :daily, :total, :start, :end, :format,
                                   :assetId, :currency,
                                   { claims: [], disclaimers: [],
                                     source: [:active, :reference, :supplier, :observedAt, :expiresAt, { facts: [] }] }],
                           settings: {}, fields: [:nome, :telefone, :matricula, :email,
                                                  { endereco: [:cep, :rua, :numero, :complemento, :bairro, :cidade, :estado],
                                                    dadosBancarios: %i[codigoBanco agencia conta digitoConta formaCredito chavePix tipoChavePixId] }]
                         }].freeze

  before_action :creative_headers, only: %i[creative_upload creative_library creative_media]

  def index
    render json: client.index(params[:resource], params[:id])
  end

  def search
    render json: client.search(params[:resource], native_params)
  end

  def prepare
    render json: client.prepare(native_params)
  end

  def creative_upload
    raise KPromotora::Client::InvalidFilter if request.raw_post.bytesize > 6.megabytes

    input = params.require(:native_input)
    raise KPromotora::Client::InvalidFilter unless input.is_a?(ActionController::Parameters)

    input = input.permit(:id, :version, :base64, :sourceReference, :rightsConfirmed).to_h
    render json: client.creative_upload(params[:campaign_id], input)
  end

  def creative_library
    render json: client.creative_library(params[:campaign_id], params[:after])
  end

  def creative_media
    asset = client.creative_media(params[:campaign_id], params[:asset_id])
    response.headers['X-Creative-Checksum'] = asset[:checksum]
    send_data asset[:bytes], type: asset[:mime], disposition: 'inline'
  end

  private

  def creative_headers
    response.headers['Cache-Control'] = 'no-store'
    response.headers['X-Content-Type-Options'] = 'nosniff'
  end

  def native_params
    input = params.require(:native_input)
    raise KPromotora::Client::InvalidFilter unless input.is_a?(ActionController::Parameters)

    input.permit(*NATIVE_QUERY_FIELDS, input: NATIVE_INPUT_FIELDS).to_h
  end

  def client
    @client ||= KPromotora::WorkspaceClient.new(account: Current.account, user: Current.user)
  end
end
