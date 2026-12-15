export function splitAmount(amount: number, participantIds: number[]): Record<number, number> {
  const ids = [...new Set(participantIds)].sort((a, b) => a - b)

  if (!Number.isSafeInteger(amount) || amount < 0) {
    throw new Error('Valor inválido para rateio.')
  }

  if (ids.length === 0) {
    throw new Error('Selecione pelo menos um participante.')
  }

  const baseAmount = Math.floor(amount / ids.length)
  const remainder = amount % ids.length

  return Object.fromEntries(ids.map((id, index) => [id, baseAmount + (index < remainder ? 1 : 0)]))
}
