# Uses ordinary labels/status callbacks, so the existing automation engine owns assignment.
class KPromotora::AttendanceService
  def initialize(conversation, attributes)
    @conversation = conversation.reload
    @attributes = attributes.symbolize_keys
  end

  def perform
    @conversation.with_lock do
      @receipt = KPromotoraAttendanceReceipt.find_or_initialize_by(account: @conversation.account, operation_id: @attributes[:operation_id])
      validate_destination!
      apply if @receipt.new_record? || @attributes[:revision] > @receipt.revision
      { revision: @receipt.revision, conversation_id: @conversation.display_id }
    end
  end

  private

  def validate_destination!
    return if @receipt.new_record?

    raise ArgumentError, 'ATTENDANCE_DESTINATION_CHANGED' if @receipt.conversation_id != @conversation.id
    raise ArgumentError, 'ATTENDANCE_TAGS_CHANGED' if @receipt.partner != @attributes[:partner] || @receipt.product != @attributes[:product]
    return unless @attributes[:revision] == @receipt.revision && @attributes[:pending] != @receipt.pending

    raise ArgumentError, 'ATTENDANCE_REVISION_CONFLICT'
  end

  def apply
    reopen = @attributes[:pending] && !@receipt.pending
    @receipt.update!(@attributes.merge(conversation: @conversation))
    labels = @conversation.label_list.to_a
    labels -= [pending_label]
    pending = KPromotoraAttendanceReceipt.where(conversation: @conversation, partner: @receipt.partner, product: @receipt.product, pending: true)
    labels << pending_label if pending.exists?
    labels |= ["kp-parceiro-#{@receipt.partner}", "kp-produto-#{@receipt.product}"]
    register_labels(labels)
    @conversation.update!(label_list: labels)
    @conversation.open! if reopen && !@conversation.open?
  end

  def register_labels(labels)
    labels.grep(/\Akp-(?:parceiro|produto|pendencia)-/).each do |title|
      @conversation.account.labels.find_or_create_by!(title: title)
    end
  end

  def pending_label
    "kp-pendencia-#{@receipt.partner}-#{@receipt.product}"
  end
end
