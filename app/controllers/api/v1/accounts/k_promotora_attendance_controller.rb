class Api::V1::Accounts::KPromotoraAttendanceController < Api::V1::Accounts::Conversations::BaseController
  def create
    return head :not_found unless ActiveModel::Type::Boolean.new.cast(ENV.fetch('K_PROMOTORA_ROUTING_ENABLED', 'false'))

    attributes = params.require(:attendance).permit(:operation_id, :revision, :partner, :product, :pending).to_h
    return head :unprocessable_entity unless valid_attributes?(attributes)

    render json: KPromotora::AttendanceService.new(@conversation, attributes).perform
  rescue ArgumentError => e
    render json: { error: e.message }, status: :conflict
  end

  private

  def valid_attributes?(attributes)
    attributes['operation_id'].to_s.match?(/\A[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}\z/i) &&
      attributes['revision'].is_a?(Integer) && attributes['revision'].positive? &&
      attributes['revision'] <= 9_007_199_254_740_991 && [true, false].include?(attributes['pending']) &&
      %w[partner product].all? { |key| attributes[key].to_s.match?(/\A[a-z0-9][a-z0-9_-]{0,39}\z/) }
  end
end
