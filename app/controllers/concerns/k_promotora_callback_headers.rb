module KPromotoraCallbackHeaders
  extend ActiveSupport::Concern

  included do
    before_action :protect_k_promotora_callback
  end

  private

  def protect_k_promotora_callback
    return unless request.path.match?(%r{\A/app/accounts/[1-9]\d*/k-promotora/confirmation/?\z})

    response.headers['Referrer-Policy'] = 'no-referrer'
    response.headers['Cache-Control'] = 'no-store'
  end
end
