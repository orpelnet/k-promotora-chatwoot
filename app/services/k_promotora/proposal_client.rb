class KPromotora::ProposalClient < KPromotora::Client
  def detail(conversation_id, operation_id)
    get(proposal_path(conversation_id, operation_id))
  end

  def begin_signature(conversation_id, operation_id)
    post("#{proposal_path(conversation_id, operation_id)}/signature-checks", {})
  end

  def signature(conversation_id, operation_id, check_id, open: false)
    validate_uuid(check_id)
    path = "#{proposal_path(conversation_id, operation_id)}/signature-checks/#{check_id}"
    get(open ? "#{path}/open" : path)
  end

  private

  def proposal_path(conversation_id, operation_id)
    raise InvalidFilter unless conversation_id.to_s.match?(/\A[1-9]\d{0,14}\z/)

    validate_uuid(operation_id)
    "/v1/conversations/#{conversation_id}/proposals/#{operation_id}"
  end

  def validate_uuid(value)
    raise InvalidFilter unless value.is_a?(String) && value.match?(/\A[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}\z/)
  end
end
