import { computed } from 'vue'
import { defineStore } from 'pinia'
import { supabase } from '@/services/supabase'
import { useAuthStore } from '@/stores/auth'
import { useFinanceStore } from '@/stores/finance'
import { useExpensesStore } from '@/stores/expenses'
import { calculateTransfers } from '@/utils/settlements'
import type { Transfer } from '@/types/settlement'

export const useSettlementsStore = defineStore('settlements', () => {
  const auth = useAuthStore()
  const finance = useFinanceStore()
  const expensesStore = useExpensesStore()
  const settlements = computed(() => finance.settlements)

  const activeSettlements = computed(() => settlements.value.filter(item => !item.reversedAt))

  function getMemberBalance(memberId: number): number {
    const originalBalance = expensesStore.getMemberBalance(memberId)
    const sent = activeSettlements.value.filter(item => item.fromMemberId === memberId)
      .reduce((total, item) => total + item.amount, 0)
    const received = activeSettlements.value.filter(item => item.toMemberId === memberId)
      .reduce((total, item) => total + item.amount, 0)
    return originalBalance + sent - received
  }

  const balances = computed(() => finance.members.map(member => ({
    memberId: member.id,
    balance: getMemberBalance(member.id),
  })))
  const pendingTransfers = computed(() => calculateTransfers(balances.value))
  const totalPending = computed(() => pendingTransfers.value.reduce((sum, item) => sum + item.amount, 0))

  async function addSettlement(transfer: Transfer) {
    const pending = pendingTransfers.value.find(item =>
      item.fromMemberId === transfer.fromMemberId && item.toMemberId === transfer.toMemberId,
    )
    if (!pending) throw new Error('Transferência pendente não encontrada. Atualize os dados.')
    if (!Number.isSafeInteger(transfer.amount) || transfer.amount <= 0 || transfer.amount > pending.amount) {
      throw new Error('Informe um valor válido dentro do saldo pendente.')
    }
    await finance.runMutation(() => supabase.rpc('register_settlement', {
      p_group_id: auth.requireMember().group_id,
      p_from_member_id: transfer.fromMemberId,
      p_to_member_id: transfer.toMemberId,
      p_amount: transfer.amount,
    }))
  }

  async function reverseSettlement(id: string) {
    await finance.runMutation(() => supabase.rpc('reverse_settlement', {
      p_group_id: auth.requireMember().group_id,
      p_settlement_id: id,
    }), 'Registro de pagamento estornado.')
  }

  return { settlements, reverseSettlement, balances, pendingTransfers, totalPending, getMemberBalance, addSettlement }
})
