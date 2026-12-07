import { flushPromises, mount } from '@vue/test-utils';
import { ref } from 'vue';
import Card from './ConversationCard.vue';
import api from 'dashboard/api/kPromotora';

const access = vi.hoisted(() => ({ allowed: null }));
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: key => key }) }));
vi.mock('dashboard/composables/store', () => ({
  useMapGetter: () => ref('1'),
}));
vi.mock('dashboard/composables/useKPromotoraAccess', () => ({
  useKPromotoraAccess: () => ({ canReadConversation: access.allowed }),
}));
vi.mock('dashboard/api/kPromotora', () => ({
  default: { conversation: vi.fn() },
}));

const render = () =>
  mount(Card, {
    props: { conversationId: 35 },
    global: { stubs: { Button: true } },
  });

describe('financial context in a conversation', () => {
  it('does not contact the backend or add controls for an ordinary operator', async () => {
    access.allowed = ref(false);
    const wrapper = render();
    await flushPromises();
    expect(api.conversation).not.toHaveBeenCalled();
    expect(wrapper.find('section').exists()).toBe(false);
    wrapper.unmount();
  });

  it('clears the previous context when the conversation changes and access fails', async () => {
    access.allowed = ref(true);
    api.conversation.mockResolvedValueOnce({
      data: {
        journeys: [
          {
            id: 'synthetic-id',
            source: 'journey',
            product: 'fgts',
            state: 'offers',
          },
        ],
      },
    });
    const wrapper = render();
    await flushPromises();
    expect(wrapper.text()).toContain('FGTS');
    api.conversation.mockRejectedValueOnce({ response: { status: 403 } });
    await wrapper.setProps({ conversationId: 36 });
    await flushPromises();
    expect(wrapper.text()).not.toContain('FGTS');
    expect(wrapper.find('[role="alert"]').exists()).toBe(true);
    wrapper.unmount();
  });
});
