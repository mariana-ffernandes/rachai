import { computed, ref } from 'vue'
import { defineStore } from 'pinia'

import { mockTrip } from '@/mocks/trip'
import { useExpensesStore } from '@/stores/expenses'
import { calculateTransfers } from '@/utils/settlements'

import type { Settlement, Transfer } from '@/types/settlement'

export const useSettlementsStore = defineStore('settlements', () => {
  const expensesStore = useExpensesStore()
  const settlements = ref<Settlement[]>([])

  function getMemberBalance(memberId: number): number {
    const originalBalance = expensesStore.getMemberBalance(memberId)

    const sent = settlements.value
      .filter((item) => item.fromMemberId === memberId)
      .reduce((total, item) => total + item.amount, 0)

    const received = settlements.value
      .filter((item) => item.toMemberId === memberId)
      .reduce((total, item) => total + item.amount, 0)

    return originalBalance + sent - received
  }

  const balances = computed(() =>
    mockTrip.members.map((member) => ({
      memberId: member.id,
      balance: getMemberBalance(member.id),
    })),
  )

  const pendingTransfers = computed(() => calculateTransfers(balances.value))

  const totalPending = computed(() =>
    pendingTransfers.value.reduce((total, item) => total + item.amount, 0),
  )

  function addSettlement(transfer: Transfer) {
    if (!Number.isSafeInteger(transfer.amount) || transfer.amount <= 0) {
      throw new Error('Informe um valor válido.')
    }

    const pending = pendingTransfers.value.find(
      (item) =>
        item.fromMemberId === transfer.fromMemberId && item.toMemberId === transfer.toMemberId,
    )

    if (!pending) {
      throw new Error('Transferência pendente não encontrada.')
    }

    if (transfer.amount > pending.amount) {
      throw new Error('O valor informado é maior que o saldo pendente.')
    }

    settlements.value.unshift({
      ...transfer,
      id: crypto.randomUUID(),
      createdAt: new Date().toISOString(),
    })
  }

  return {
    settlements,
    balances,
    pendingTransfers,
    totalPending,
    getMemberBalance,
    addSettlement,
  }
})
