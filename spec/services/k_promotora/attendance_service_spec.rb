require 'rails_helper'

RSpec.describe KPromotora::AttendanceService do
  let(:conversation) { create(:conversation, status: :resolved) }
  let(:attributes) { { operation_id: SecureRandom.uuid, revision: 1, partner: 'presenca', product: 'clt', pending: true } }

  def apply(attributes)
    described_class.new(conversation, attributes).perform
    conversation.reload
  end

  it 'merges labels, opens one pending episode and preserves the assigned operator' do
    agent = create(:user, account: conversation.account)
    conversation.update!(assignee: agent, label_list: ['cliente-prioritario'])
    apply(attributes)
    expect(conversation.label_list).to include('cliente-prioritario', 'kp-parceiro-presenca', 'kp-produto-clt', 'kp-pendencia-presenca-clt')
    expect(conversation).to be_open
    expect(conversation.assignee).to eq(agent)
    conversation.resolved!
    apply(attributes)
    expect(conversation).to be_resolved
    apply(attributes.merge(revision: 2, pending: false))
    expect(conversation.label_list).not_to include('kp-pendencia-presenca-clt')
    apply(attributes.merge(revision: 3))
    expect(conversation).to be_open
    expect(conversation.assignee).to eq(agent)
  end

  it 'keeps another operation pending, ignores older responses and rejects conflicting revisions' do
    apply(attributes)
    other = attributes.merge(operation_id: SecureRandom.uuid)
    apply(other)
    apply(attributes.merge(revision: 2, pending: false))
    expect(conversation.label_list).to include('kp-pendencia-presenca-clt')
    apply(attributes)
    expect(KPromotoraAttendanceReceipt.find_by(operation_id: attributes[:operation_id]).pending).to be(false)
    expect { apply(other.merge(pending: false)) }.to raise_error(ArgumentError, 'ATTENDANCE_REVISION_CONFLICT')
    apply(other.merge(revision: 2, pending: false))
    expect(conversation.label_list).not_to include('kp-pendencia-presenca-clt')
  end

  it 'keeps partner pending tags separate and refuses to move a receipt between conversations' do
    apply(attributes)
    apply(attributes.merge(operation_id: SecureRandom.uuid, partner: 'facta'))
    apply(attributes.merge(revision: 2, pending: false))
    expect(conversation.label_list).to include('kp-pendencia-facta-clt')
    expect(conversation.label_list).not_to include('kp-pendencia-presenca-clt')
    other = create(:conversation, account: conversation.account)
    expect { described_class.new(other, attributes).perform }.to raise_error(ArgumentError, 'ATTENDANCE_DESTINATION_CHANGED')
  end

  it 'uses a native automation to assign the partner team and agent only while unassigned' do
    team = create(:team, account: conversation.account, allow_auto_assign: false)
    agent = create(:user, account: conversation.account)
    create(:team_member, team: team, user: agent)
    create(:inbox_member, inbox: conversation.inbox, user: agent)
    rule = create(:automation_rule, account: conversation.account, event_name: 'conversation_updated',
                                    conditions: [
                                      { attribute_key: 'labels', filter_operator: 'equal_to', values: ['kp-pendencia-presenca-clt'],
                                        query_operator: 'AND' },
                                      { attribute_key: 'assignee_id', filter_operator: 'is_not_present', values: [], query_operator: nil }
                                    ], actions: [
                                      { action_name: 'assign_team', action_params: [team.id] },
                                      { action_name: 'assign_agent', action_params: [agent.id] }
                                    ])
    apply(attributes)
    expect(conversation.account.labels.pluck(:title)).to include('kp-pendencia-presenca-clt')
    expect(AutomationRules::ConditionsFilterService.new(rule, conversation).perform).to be(true)
    AutomationRules::ActionService.new(rule, conversation.account, conversation).perform
    conversation.reload
    expect(conversation.team).to eq(team)
    expect(conversation.assignee).to eq(agent)
    expect(AutomationRules::ConditionsFilterService.new(rule, conversation).perform).to be(false)
  end
end
