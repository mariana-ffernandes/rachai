import { computed, ref } from 'vue'
import { defineStore } from 'pinia'

import type { Expense } from '@/types/expense'
import { splitAmount } from '@/utils/split'
import { mockTrip } from '@/mocks/trip'
import { usePurchasesStore } from '@/stores/purchases'

export const useExpensesStore = defineStore('expenses', () => {
  const expenses = ref<Expense[]>([])

  const totalSpent = computed(() =>
    expenses.value.reduce((total, expense) => total + expense.amount, 0),
  )

  function getMemberPaid(memberId: number): number {
    return expenses.value
      .filter((expense) => expense.paidById === memberId)
      .reduce((total, expense) => total + expense.amount, 0)
  }

  function getMemberShare(memberId: number): number {
    return expenses.value.reduce((total, expense) => {
      const shares = splitAmount(expense.amount, expense.participantIds)

      return total + (shares[memberId] ?? 0)
    }, 0)
  }

  function getMemberBalance(memberId: number): number {
    return getMemberPaid(memberId) - getMemberShare(memberId)
  }

  function addExpense(expense: Omit<Expense, 'id' | 'createdAt'>) {
    // Validação dos dados
    if (!expense.description.trim() || expense.amount <= 0) {
      throw new Error('Dados da despesa inválidos.')
    }

    // Validação dos integrantes
    const validIds = mockTrip.members.map((member) => member.id)

    if (
      !validIds.includes(expense.paidById) ||
      expense.participantIds.some((id) => !validIds.includes(id))
    ) {
      throw new Error('Integrante inválido.')
    }

    // Validação do rateio
    splitAmount(expense.amount, expense.participantIds)

    // Validação da compra planejada
    if (expense.plannedPurchaseId) {
      const purchasesStore = usePurchasesStore()

      const purchaseExists = purchasesStore.purchases.some(
        (purchase) => purchase.id === expense.plannedPurchaseId,
      )

      if (!purchaseExists) {
        throw new Error('Compra planejada não encontrada.')
      }

      const alreadyPurchased = expenses.value.some(
        (item) => item.plannedPurchaseId === expense.plannedPurchaseId,
      )

      if (alreadyPurchased) {
        throw new Error('Esta compra já possui uma despesa registrada.')
      }
    }

    // Inserção somente após todas as validações
    expenses.value.unshift({
      ...expense,
      description: expense.description.trim(),
      participantIds: [...new Set(expense.participantIds)],
      id: crypto.randomUUID(),
      createdAt: new Date().toISOString(),
    })
  }

  function removeExpense(id: string) {
    expenses.value = expenses.value.filter((expense) => expense.id !== id)
  }

  return {
    expenses,
    totalSpent,
    getMemberPaid,
    getMemberShare,
    getMemberBalance,
    addExpense,
    removeExpense,
  }
})
