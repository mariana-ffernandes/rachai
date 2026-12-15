import { computed, ref, shallowRef } from 'vue'
import { defineStore } from 'pinia'
import { supabase } from '@/services/supabase'
import { useAuthStore } from '@/stores/auth'
import type { PlannedPurchase } from '@/types/purchase'
import type { Expense } from '@/types/expense'
import type { Settlement } from '@/types/settlement'

interface Trip {
  id: string
  name: string
  startDate: string | null
  endDate: string | null
}

export interface FinancialMember {
  id: number
  name: string
  initials: string
  color: string
}

export type StoredPurchase = PlannedPurchase & { revision: number }
export type StoredSettlement = Settlement & { reversedAt: string | null; reversedById: number | null }

export type StoredExpense = Omit<Expense, 'plannedPurchaseId'> & {
  plannedPurchaseId: string | null
  revision: number
  shares: Record<number, number>
}

interface FinancialSnapshot {
  trip: Trip
  members: { id: number; name: string }[]
  purchases: StoredPurchase[]
  expenses: StoredExpense[]
  settlements: StoredSettlement[]
}

const memberColors = [
  'bg-emerald-100 text-emerald-800',
  'bg-blue-100 text-blue-800',
  'bg-amber-100 text-amber-800',
  'bg-purple-100 text-purple-800',
] as const

type RpcResult = { error: { message: string } | null }

export const useFinanceStore = defineStore('finance', () => {
  const auth = useAuthStore()
  const snapshot = shallowRef<FinancialSnapshot | null>(null)
  const loadedScope = ref('')
  const loading = ref(false)
  const busy = ref(false)
  const error = ref('')
  const notice = ref('')
  function clearNotice() { notice.value = '' }

  const scope = computed(() => {
    const member = auth.member
    return member ? `${member.user_id}:${member.group_id}` : ''
  })

  const ready = computed(() =>
    Boolean(scope.value && loadedScope.value === scope.value && snapshot.value),
  )
  const canWrite = computed(() => ready.value && !busy.value && !error.value)
  const members = computed<FinancialMember[]>(() =>
    (ready.value ? snapshot.value?.members ?? [] : []).map((member, index) => ({
      ...member,
      initials: member.name.slice(0, 2).toUpperCase(),
      color: memberColors[index % memberColors.length] ?? memberColors[0],
    })),
  )
  const purchases = computed(() => ready.value ? snapshot.value?.purchases ?? [] : [])
  const expenses = computed(() => ready.value ? snapshot.value?.expenses ?? [] : [])
  const settlements = computed(() => ready.value ? snapshot.value?.settlements ?? [] : [])

  function requireTrip(): Trip & { members: FinancialMember[] } {
    if (!ready.value || !snapshot.value) {
      throw new Error('Dados do grupo ainda não carregados.')
    }
    return { ...snapshot.value.trip, members: members.value }
  }

  // Ignora respostas antigas quando uma leitura mais recente foi iniciada.
  let readVersion = 0

  async function fetchSnapshot(): Promise<boolean> {
    const version = ++readVersion
    const requestedScope = scope.value
    loading.value = true
    try {
      const groupId = auth.requireMember().group_id
      const { data, error: rpcError } = await supabase.rpc('get_financial_snapshot', {
        p_group_id: groupId,
      })
      if (rpcError) throw new Error(rpcError.message)
      if (!data) throw new Error('Grupo não encontrado ou acesso não autorizado.')
      if (version !== readVersion || requestedScope !== scope.value) return false

      snapshot.value = data as FinancialSnapshot
      loadedScope.value = requestedScope
      error.value = ''
      return true
    } catch (err) {
      if (version === readVersion && requestedScope === scope.value) {
        error.value = err instanceof Error ? err.message : 'Não foi possível carregar os dados.'
      }
      return false
    } finally {
      if (version === readVersion) loading.value = false
    }
  }

  async function refresh(): Promise<boolean> {
    if (busy.value || loading.value || !scope.value) return false
    return fetchSnapshot()
  }

  async function runMutation(operation: () => PromiseLike<RpcResult>, message = 'Operação concluída com sucesso.'): Promise<void> {
    // Não libere a trava de uma operação já em execução.
    if (!canWrite.value) throw new Error('Aguarde ou atualize os dados antes de continuar.')
    busy.value = true
    notice.value = ''
    try {
      try {
        const { error: rpcError } = await operation()
        if (rpcError) throw new Error(rpcError.message)
      } catch (err) {
        // A conexão pode cair após a gravação. Consulte antes de repetir.
        await fetchSnapshot()
        throw new Error(
          `${err instanceof Error ? err.message : 'Falha na comunicação.'} Confira os registros antes de tentar novamente.`,
        )
      }
      // A gravação foi confirmada. Se a leitura falhar, não anuncie falha no salvamento.
      // O layout exibe um aviso e novas operações ficam bloqueadas até atualizar.
      await fetchSnapshot()
      notice.value = message
    } finally {
      busy.value = false
    }
  }

  return {
    snapshot, loadedScope, ready, loading, busy, error, canWrite, notice, clearNotice,
    members, purchases, expenses, settlements,
    requireTrip, refresh, runMutation,
  }
})
