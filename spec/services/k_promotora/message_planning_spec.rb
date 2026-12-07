require 'rails_helper'

RSpec.describe KPromotora::MessagePlanning do
  let(:account) { create(:account) }
  let(:user) { create(:user, account: account) }
  let(:channel) { create(:channel_whatsapp, account: account, provider: 'whatsapp_cloud', validate_provider_config: false, sync_templates: false) }
  let(:contact) { create(:contact, :with_phone_number, account: account) }
  let(:template) do
    { 'name' => 'hello', 'language' => 'pt_BR', 'status' => 'APPROVED', 'category' => 'MARKETING',
      'components' => [{ 'type' => 'BODY', 'text' => 'Olá {{1}}' }] }
  end
  let(:payload) do
    { 'title' => 'Test campaign', 'message' => 'preview', 'product' => 'clt', 'inbox_id' => channel.inbox.id,
      'contact_ids' => [contact.id], 'scheduled_at' => 2.hours.from_now.iso8601,
      'template_params' => { 'name' => 'hello', 'language' => 'pt_BR', 'processed_params' => { 'body' => { '1' => 'Cliente' } } } }
  end
  let(:service) { described_class.new(account: account, user: user) }
  let(:client) { instance_double(KPromotora::WorkspaceClient) }
  let(:caps) do
    instance_double(KPromotora::Client,
                    capabilities: { 'capabilities' => %w[marketing:read marketing:edit marketing:approve marketing:publish marketing:pause] })
  end

  around do |example|
    with_modified_env('K_PROMOTORA_BRIDGE_ENABLED' => 'true', 'K_PROMOTORA_BRIDGE_ACCOUNT_ID' => account.id.to_s,
                      'K_PROMOTORA_BRIDGE_ISSUER' => 'cw-native', 'K_PROMOTORA_BRIDGE_ENVIRONMENT' => 'staging',
                      'K_PROMOTORA_MESSAGES_CONTROL_ENABLED' => 'true', 'K_PROMOTORA_MESSAGES_SEND_ENABLED' => 'true') { example.run }
  end

  before do
    allow(KPromotora::Client).to receive(:new).and_return(caps)
    allow(KPromotora::WorkspaceClient).to receive(:new).and_return(client)
    channel.update!(message_templates: [template])
    account.enable_features!(:campaigns)
  end

  def proof(plan, action, command)
    allow(client).to receive(:index).with('message-authorizations', command).and_return(
      { 'id' => command, 'target' => plan.id, 'revision' => plan.revision, 'digest' => plan.digest, 'action' => action,
        'expires_at' => 1.day.from_now.iso8601 }
    )
  end

  it 'keeps executable campaigns absent until exact approval and schedule, with idempotent materialization' do
    plan = service.save(SecureRandom.uuid, 0, payload)
    expect(plan.payload['message']).to eq('Olá Cliente')
    expect(account.campaigns.count).to eq(0)
    approve = SecureRandom.uuid
    schedule = SecureRandom.uuid
    proof(plan, 'approve', approve)
    service.apply(plan.id, approve, 'approve')
    proof(plan, 'schedule', schedule)
    service.apply(plan.id, schedule, 'schedule')
    service.apply(plan.id, schedule, 'schedule')
    expect(account.campaigns.count).to eq(1)
    expect(plan.reload.state).to eq('scheduled')
    expect { plan.campaign.update!(message: 'bypass') }.to raise_error(ActiveRecord::RecordInvalid)
    expect { create(:campaign, account: account, inbox: channel.inbox) }.to raise_error(ActiveRecord::RecordInvalid)
  end

  it 'invalidates approval on edit and rejects stale proofs and foreign contacts' do
    plan = service.save(SecureRandom.uuid, 0, payload)
    command = SecureRandom.uuid
    proof(plan, 'approve', command)
    service.save(plan.id, 1, payload.merge('title' => 'New title'))
    expect { service.apply(plan.id, command, 'approve') }.to raise_error(KPromotora::Client::Conflict)
    expect { service.save(SecureRandom.uuid, 0, payload.merge('contact_ids' => [create(:contact).id])) }.to raise_error(ActiveRecord::RecordInvalid)
  end

  it 'checks consent at send time and never replays a lost response, including Enterprise batches' do
    plan = service.save(SecureRandom.uuid, 0, payload)
    approve = SecureRandom.uuid
    schedule = SecureRandom.uuid
    proof(plan, 'approve', approve)
    service.apply(plan.id, approve, 'approve')
    proof(plan, 'schedule', schedule)
    service.apply(plan.id, schedule, 'schedule')
    travel_to 3.hours.from_now
    consent = KPromotora::MarketingConsent.create!(account: account, inbox: channel.inbox, contact: contact, product: 'clt',
                                                   evidence: 'Synthetic explicit consent', observed_at: 1.hour.ago,
                                                   expires_at: 1.day.from_now, authorization_id: SecureRandom.uuid)
    campaign = plan.reload.campaign
    request = stub_request(:post, /graph.facebook.com.*messages/).to_timeout
    Whatsapp::OneoffCampaignService.new(campaign: campaign).perform_batch(0)
    expect(plan.deliveries.first.state).to eq('unknown')
    plan.reload.update!(state: 'scheduled')
    consent.update!(revoked_at: Time.current)
    Whatsapp::OneoffCampaignService.new(campaign: campaign).perform_batch(0)
    expect(plan.deliveries.count).to eq(1)
    expect(request).to have_been_requested.once
  end

  it 'suppresses missing consent and refuses background and direct API bypasses' do
    plan = service.save(SecureRandom.uuid, 0, payload)
    approve = SecureRandom.uuid
    schedule = SecureRandom.uuid
    proof(plan, 'approve', approve)
    service.apply(plan.id, approve, 'approve')
    proof(plan, 'schedule', schedule)
    service.apply(plan.id, schedule, 'schedule')
    travel_to 3.hours.from_now
    Whatsapp::OneoffCampaignService.new(campaign: plan.reload.campaign).perform_batch(0)
    expect(plan.deliveries.first.attributes.slice('state', 'reason')).to eq('state' => 'suppressed', 'reason' => 'CONSENT_REQUIRED')
    plan.update!(state: 'paused')
    expect { Whatsapp::OneoffCampaignService.new(campaign: plan.campaign).perform_batch(0) }.to raise_error(KPromotora::Client::Forbidden)
  end

  it 'keeps native status receipts scoped and monotonic and revokes explicit opt-outs before another send' do
    plan = service.save(SecureRandom.uuid, 0, payload)
    conversation = create(:conversation, account: account, inbox: channel.inbox, contact: contact)
    delivery = plan.deliveries.create!(contact: contact, digest: plan.digest, state: 'accepted', provider_id: 'wamid.synthetic')
    KPromotora::MessageReceipt.record(channel.inbox, { id: 'wamid.synthetic', status: 'read' })
    KPromotora::MessageReceipt.record(channel.inbox, { id: 'wamid.synthetic', status: 'sent' })
    expect(delivery.reload.state).to eq('read')
    reply = build(:message, account: account, inbox: channel.inbox, conversation: conversation, sender: contact,
                            message_type: :incoming, source_id: 'wamid.inbound', created_at: Time.current,
                            content_attributes: { 'in_reply_to_external_id' => 'wamid.synthetic' })
    expect(KPromotora::MessageAttribution.for(reply)).to include(namespace: 'chatwoot', campaignId: plan.id)
    reply.content_attributes = { 'k_promotora_attribution' => { 'campaignId' => plan.id } }
    expect(KPromotora::MessageAttribution.for(reply)).to be_nil
    consent = KPromotora::MarketingConsent.create!(account: account, inbox: channel.inbox, contact: contact, product: 'clt',
                                                   evidence: 'Synthetic explicit consent', observed_at: 1.hour.ago,
                                                   expires_at: 1.day.from_now, authorization_id: SecureRandom.uuid)
    reply.content = 'parar'
    with_modified_env('K_PROMOTORA_MESSAGES_CONTROL_ENABLED' => 'false') { KPromotora::MarketingOptOut.record(reply) }
    expect(consent.reload.revoked_at).to be_present
    expect(contact.reload.custom_attributes['marketing_opt_out']).to be(true)
  end
end
