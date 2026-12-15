import { computed } from 'vue'
import { defineStore } from 'pinia'
import { supabase } from '@/services/supabase'
import { useAuthStore } from '@/stores/auth'
import { useFinanceStore } from '@/stores/finance'
import type { Expense } from '@/types/expense'

export const useExpensesStore = defineStore('expenses', () => {
  const auth = useAuthStore()
  const finance = useFinanceStore()
  const expenses = computed(() => finance.expenses)
  const totalSpent = computed(() =>
    expenses.value.reduce((total, expense) => total + expense.amount, 0),
  )

  function getMemberPaid(memberId: number): number {
    return expenses.value.filter(expense => expense.paidById === memberId)
      .reduce((total, expense) => total + expense.amount, 0)
  }

  function getMemberShare(memberId: number): number {
    return expenses.value.reduce((total, expense) => total + (expense.shares[memberId] ?? 0), 0)
  }

  function getMemberBalance(memberId: number): number {
    return getMemberPaid(memberId) - getMemberShare(memberId)
  }

  async function addExpense(expense: Omit<Expense, 'id' | 'createdAt'>) {
    await finance.runMutation(() => supabase.rpc('create_expense', {
      p_group_id: auth.requireMember().group_id,
      p_description: expense.description,
      p_category: expense.category,
      p_amount: expense.amount,
      p_paid_by_id: expense.paidById,
      p_participant_ids: expense.participantIds,
      p_planned_purchase_id: expense.plannedPurchaseId ?? null,
    }))
  }

  async function updateExpense(id: string, revision: number, expense: Omit<Expense, 'id' | 'createdAt' | 'plannedPurchaseId'>) {
    await finance.runMutation(() => supabase.rpc('update_expense', {
      p_group_id: auth.requireMember().group_id,
      p_expense_id: id,
      p_expected_revision: revision,
      p_description: expense.description,
      p_category: expense.category,
      p_amount: expense.amount,
      p_paid_by_id: expense.paidById,
      p_participant_ids: expense.participantIds,
    }), 'Despesa atualizada e rateios recalculados.')
  }

  async function removeExpense(id: string) {
    await finance.runMutation(() => supabase.rpc('delete_expense', {
      p_group_id: auth.requireMember().group_id,
      p_expense_id: id,
    }))
  }

  return { expenses, totalSpent, getMemberPaid, getMemberShare, getMemberBalance, addExpense, updateExpense, removeExpense }
})
