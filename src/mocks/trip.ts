import type { Expense } from '@/types/expense'

export const mockTrip = {
  id: 1,
  name: 'Réveillon em Ubatuba',
  startDate: '2026-12-30',
  endDate: '2027-01-05',

  members: [
    {
      id: 1,
      name: 'Marifer',
      initials: 'MA',
      color: 'bg-emerald-100 text-emerald-800',
    },
    {
      id: 2,
      name: 'Bié',
      initials: 'GB',
      color: 'bg-blue-100 text-blue-800',
    },
    {
      id: 3,
      name: 'Gabi',
      initials: 'GA',
      color: 'bg-amber-100 text-amber-800',
    },
    {
      id: 4,
      name: 'Fer',
      initials: 'FE',
      color: 'bg-purple-100 text-purple-800',
    },
  ],

  summary: {
    plannedAmount: 0,
    spentAmount: 0,
    amountToPay: 0,
    amountToReceive: 0,
  },
  expenses: [] as Expense[],
}
