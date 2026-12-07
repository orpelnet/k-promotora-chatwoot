class KPromotora::CommandClient < KPromotora::Client
  def confirm(command:)
    post('/v1/hub/confirmations', { command: command })
  end

  def complete(authorization:)
    post('/v1/hub/confirmation-callback', authorization)
  end

  def status(id)
    raise InvalidFilter unless id.is_a?(String) && id.match?(/\A[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}\z/)

    get("/v1/hub/commands/#{id}")
  end
end
