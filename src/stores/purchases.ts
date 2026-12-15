import { computed, ref } from 'vue'
import { defineStore } from 'pinia'

import type { PlannedPurchase } from '@/types/purchase'
import { splitAmount } from '@/utils/split'

export const usePurchasesStore = defineStore('purchases', () => {
  const purchases = ref<PlannedPurchase[]>([])

  const totalPlanned = computed(() =>
    purchases.value.reduce((total, purchase) => total + purchase.estimatedAmount, 0),
  )

  function getMemberShare(memberId: number): number {
    return purchases.value.reduce((total, purchase) => {
      const shares = splitAmount(purchase.estimatedAmount, purchase.participantIds)

      return total + (shares[memberId] ?? 0)
    }, 0)
  }

  function addPurchase(purchase: Omit<PlannedPurchase, 'id' | 'createdAt'>) {
    if (!purchase.description.trim() || purchase.estimatedAmount <= 0) {
      throw new Error('Dados da compra inválidos.')
    }

    splitAmount(purchase.estimatedAmount, purchase.participantIds)

    purchases.value.unshift({
      ...purchase,
      description: purchase.description.trim(),
      participantIds: [...new Set(purchase.participantIds)],
      id: crypto.randomUUID(),
      createdAt: new Date().toISOString(),
    })
  }

  function removePurchase(id: string) {
    purchases.value = purchases.value.filter((purchase) => purchase.id !== id)
  }

  return {
    purchases,
    totalPlanned,
    getMemberShare,
    addPurchase,
    removePurchase,
  }
})
