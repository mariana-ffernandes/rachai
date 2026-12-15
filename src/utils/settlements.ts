import type { MemberBalance, Transfer } from '@/types/settlement'

export function calculateTransfers(balances: MemberBalance[]): Transfer[] {
  const debtors = balances
    .filter((member) => member.balance < 0)
    .map((member) => ({
      memberId: member.memberId,
      amount: Math.abs(member.balance),
    }))
    .sort((a, b) => b.amount - a.amount || a.memberId - b.memberId)

  const creditors = balances
    .filter((member) => member.balance > 0)
    .map((member) => ({
      memberId: member.memberId,
      amount: member.balance,
    }))
    .sort((a, b) => b.amount - a.amount || a.memberId - b.memberId)

  const transfers: Transfer[] = []

  for (const debtor of debtors) {
    for (const creditor of creditors) {
      if (debtor.amount === 0) break
      if (creditor.amount === 0) continue

      const amount = Math.min(debtor.amount, creditor.amount)

      transfers.push({
        fromMemberId: debtor.memberId,
        toMemberId: creditor.memberId,
        amount,
      })

      debtor.amount -= amount
      creditor.amount -= amount
    }
  }

  return transfers
}
