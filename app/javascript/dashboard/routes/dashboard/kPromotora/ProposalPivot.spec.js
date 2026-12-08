import { mount } from '@vue/test-utils';
import { ref } from 'vue';
import ProposalPivot from './ProposalPivot.vue';
vi.mock('vue-i18n', () => ({
  useI18n: () => ({
    t: (key, values) => (values?.id ? `${key} ${values.id}` : key),
    locale: ref('pt_BR'),
  }),
}));
it('pivots independent partner proposals without merging journeys or replacing proposals in the same cell', async () => {
  const proposals = [
    {
      id: 'a',
      request_id: 'worker:request-1',
      request_reference: 'journey-1',
      customer_name: 'Synthetic customer',
      partner: 'bank-a',
      partner_name: 'Bank A',
      product: 'clt',
      remote_id: '101',
      status: 'Pending',
      observed_at: '2026-12-07T12:00:00Z',
    },
    {
      id: 'b',
      request_id: 'worker:request-1',
      request_reference: 'journey-1',
      customer_name: 'Synthetic customer',
      partner: 'bank-b',
      partner_name: 'Bank B',
      product: 'clt',
      remote_id: '202',
      status: 'Approved',
    },
    {
      id: 'c',
      request_id: 'worker:request-2',
      request_reference: 'journey-2',
      customer_name: 'Synthetic customer',
      partner: 'bank-a',
      partner_name: 'Bank A',
      product: 'clt',
      remote_id: '303',
      status: 'Paid',
    },
  ];
  const wrapper = mount(ProposalPivot, {
    props: { proposals },
    global: {
      stubs: {
        Button: { props: ['label'], template: '<button>{{label}}</button>' },
      },
    },
  });
  expect(wrapper.findAll('thead th').map(header => header.text())).toEqual([
    'K_PROMOTORA.PIVOT.REQUEST',
    'Bank A',
    'Bank B',
  ]);
  const rows = wrapper.findAll('tbody tr');
  expect(rows).toHaveLength(2);
  expect(rows[0].text()).toContain('101');
  expect(rows[0].text()).toContain('202');
  expect(rows[1].text()).toContain('303');
  expect(rows[1].text()).not.toContain('202');
  await rows[0].findAll('button')[1].trigger('click');
  expect(wrapper.emitted('open')).toEqual([['b']]);
  wrapper.unmount();
});

it('identifies synthetic proposals in the partner table', () => {
  const wrapper = mount(ProposalPivot, {
    props: {
      proposals: [
        {
          id: 'test',
          request_id: 'journey:test',
          product: 'clt',
          remote_id: '9000000031',
          account_key: 'synthetic:session',
        },
      ],
    },
    global: { stubs: { Button: true } },
  });
  expect(wrapper.text()).toContain('K_PROMOTORA.PIVOT.SYNTHETIC');
  wrapper.unmount();
});
