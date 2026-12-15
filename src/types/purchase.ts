export type PurchaseCategory =
  'Bebidas' | 'Narguilé' | 'Mercado' | 'Transporte' | 'Hospedagem' | 'Outros'

export interface PlannedPurchase {
  id: string
  description: string
  category: PurchaseCategory
  estimatedAmount: number
  participantIds: number[]
  createdAt: string
}
