import type { PurchaseCategory } from '@/types/purchase'

export interface Expense {
  id: string
  description: string
  category: PurchaseCategory
  amount: number
  paidById: number
  participantIds: number[]
  createdAt: string
  plannedPurchaseId?: string
}
