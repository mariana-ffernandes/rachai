import { computed } from 'vue'
import { defineStore } from 'pinia'
import { supabase } from '@/services/supabase'
import { useAuthStore } from '@/stores/auth'
import { useFinanceStore } from '@/stores/finance'
import { splitAmount } from '@/utils/split'
import type { PlannedPurchase } from '@/types/purchase'

export const usePurchasesStore = defineStore('purchases', () => {
  const auth = useAuthStore()
  const finance = useFinanceStore()
  const purchases = computed(() => finance.purchases)
  const totalPlanned = computed(() =>
    purchases.value.reduce((total, purchase) => total + purchase.estimatedAmount, 0),
  )

  function getMemberShare(memberId: number): number {
    return purchases.value.reduce((total, purchase) =>
      total + (splitAmount(purchase.estimatedAmount, purchase.participantIds)[memberId] ?? 0), 0)
  }

  async function addPurchase(purchase: Omit<PlannedPurchase, 'id' | 'createdAt'>) {
    await finance.runMutation(() => supabase.rpc('create_planned_purchase', {
      p_group_id: auth.requireMember().group_id,
      p_description: purchase.description,
      p_category: purchase.category,
      p_estimated_amount: purchase.estimatedAmount,
      p_participant_ids: purchase.participantIds,
    }))
  }

  async function updatePurchase(id: string, revision: number, purchase: Omit<PlannedPurchase, 'id' | 'createdAt'>) {
    await finance.runMutation(() => supabase.rpc('update_planned_purchase', {
      p_group_id: auth.requireMember().group_id,
      p_purchase_id: id,
      p_expected_revision: revision,
      p_description: purchase.description,
      p_category: purchase.category,
      p_estimated_amount: purchase.estimatedAmount,
      p_participant_ids: purchase.participantIds,
    }), 'Compra atualizada.')
  }

  async function removePurchase(id: string) {
    await finance.runMutation(() => supabase.rpc('delete_planned_purchase', {
      p_group_id: auth.requireMember().group_id,
      p_purchase_id: id,
    }))
  }

  return { purchases, totalPlanned, getMemberShare, addPurchase, updatePurchase, removePurchase }
})
