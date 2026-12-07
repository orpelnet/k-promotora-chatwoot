class Api::V1::Accounts::KPromotoraContentController < Api::V1::Accounts::KPromotoraCommandsController
  before_action do
    response.headers['Cache-Control'] = 'no-store'
    response.headers['X-Content-Type-Options'] = 'nosniff'
  end

  def upload
    raise KPromotora::Client::InvalidFilter if request.raw_post.bytesize > 18.megabytes

    input = params.require(:native_input).permit(:id, :kind, :format, :base64, :title, :copy, :product, :start, :end,
                                                 :sourceReference, :rightsConfirmed, slides: [], crop: %i[left top width height]).to_h
    render json: client.upload(input)
  end

  def media
    file = client.media(params[:id])
    response.headers['X-Creative-Checksum'] = file[:checksum]
    send_data file[:bytes], type: file[:mime], disposition: params[:download] == 'true' ? 'attachment' : 'inline',
                            filename: "creative-#{params[:id]}.#{file[:mime] == 'video/mp4' ? 'mp4' : 'png'}"
  end

  private

  def client
    @client ||= KPromotora::ContentClient.new(account: Current.account, user: Current.user)
  end
end
