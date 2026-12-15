<script setup lang="ts">
import { computed, ref } from 'vue'
import { ArrowRight, CheckCircle, Wallet, X, Undo2 } from '@lucide/vue'
import { useAuthStore } from '@/stores/auth'
import { useFinanceStore } from '@/stores/finance'
import type { StoredSettlement } from '@/stores/finance'
import { useSettlementsStore } from '@/stores/settlements'
import { formatCurrency } from '@/utils/currency'
import type { Transfer } from '@/types/settlement'

const auth = useAuthStore()
const finance = useFinanceStore()
const store = useSettlementsStore()
const members = computed(() => finance.members)
const currentUserId = auth.requireMember().id
const selectedTransfer = ref<Transfer | null>(null)
const amount = ref('')
const error = ref('')
const myBalance = computed(() => store.getMemberBalance(currentUserId))
const currentPending = computed(() => {
  const selected = selectedTransfer.value
  if (!selected) return undefined
  return store.pendingTransfers.find(transfer =>
    transfer.fromMemberId === selected.fromMemberId && transfer.toMemberId === selected.toMemberId,
  )
})

function getMemberName(id: number): string {
  return members.value.find(member => member.id === id)?.name ?? 'Integrante'
}

function canReverse(payment: StoredSettlement) {
  return !payment.reversedAt && (auth.isAdmin || payment.fromMemberId === currentUserId || payment.toMemberId === currentUserId)
}

async function reversePayment(payment: StoredSettlement) {
  if (!finance.canWrite || !canReverse(payment)) return
  if (!window.confirm('Estornar este registro? Isso reabre o saldo correspondente, mas NÃO devolve dinheiro pelo banco.')) return
  try {
    await store.reverseSettlement(payment.id)
    closePayment()
  } catch (err) {
    window.alert(err instanceof Error ? err.message : 'Não foi possível estornar o pagamento.')
  }
}

function openPayment(transfer: Transfer) {
  if (!finance.canWrite) return
  selectedTransfer.value = { ...transfer }
  amount.value = (transfer.amount / 100).toFixed(2).replace('.', ',')
  error.value = ''
}

function closePayment() {
  selectedTransfer.value = null
  amount.value = ''
  error.value = ''
}

async function confirmPayment() {
  if (!finance.canWrite || !selectedTransfer.value) return
  error.value = ''
  const transfer = selectedTransfer.value
  if (!/^\d{1,9}([,.]\d{1,2})?$/.test(amount.value.trim())) {
    error.value = 'Informe um valor válido.'
    return
  }
  const cents = Math.round(Number(amount.value.trim().replace(',', '.')) * 100)
  if (!currentPending.value) {
    error.value = 'Esta transferência não está mais pendente. Confira os dados atualizados.'
    return
  }
  if (cents <= 0 || cents > currentPending.value.amount) {
    error.value = 'Informe um valor positivo dentro do saldo pendente.'
    return
  }
  try {
    await store.addSettlement({ ...transfer, amount: cents })
    closePayment()
  } catch (err) {
    error.value = err instanceof Error ? err.message : 'Não foi possível registrar o pagamento.'
  }
}
</script>

<template>
  <div class="space-y-5">
    <section>
      <h1 class="text-2xl font-bold text-slate-900">Acerto de contas</h1>
      <p class="mt-1 text-sm text-slate-500">Organize os pagamentos do grupo.</p>
    </section>
    <section class="rounded-3xl bg-emerald-800 p-5 text-white">
      <p class="text-sm text-emerald-200">Seu saldo pendente</p>
      <p class="mt-1 text-3xl font-bold">{{ formatCurrency(Math.abs(myBalance)) }}</p>
      <p class="mt-2 text-sm text-emerald-100">
        {{ myBalance > 0 ? 'Você tem valores a receber' : myBalance < 0 ? 'Você tem valores a pagar' : 'Você está em dia!' }}
      </p>
      <div class="my-4 border-t border-white/20"></div>
      <p class="text-xs text-emerald-200">Total pendente do grupo</p>
      <p class="mt-1 text-xl font-semibold">{{ formatCurrency(store.totalPending) }}</p>
    </section>
    <section class="space-y-3">
      <h2 class="font-semibold text-slate-800">Saldo dos integrantes</h2>
      <div class="divide-y divide-slate-100 rounded-2xl bg-white p-4 shadow-sm">
        <div v-for="member in members" :key="member.id" class="flex items-center gap-3 py-3">
          <div class="flex h-10 w-10 items-center justify-center rounded-full text-xs font-bold" :class="member.color">{{ member.initials }}</div>
          <div class="flex-1">
            <p class="text-sm font-semibold">{{ member.name }}</p>
            <p class="text-xs text-slate-500">{{ store.getMemberBalance(member.id) > 0 ? 'A receber' : store.getMemberBalance(member.id) < 0 ? 'A pagar' : 'Quitado' }}</p>
          </div>
          <p class="text-sm font-bold" :class="{
            'text-emerald-600': store.getMemberBalance(member.id) > 0,
            'text-red-600': store.getMemberBalance(member.id) < 0,
            'text-slate-400': store.getMemberBalance(member.id) === 0,
          }">{{ formatCurrency(store.getMemberBalance(member.id)) }}</p>
        </div>
      </div>
    </section>
    <section class="space-y-3">
      <h2 class="font-semibold text-slate-800">Transferências pendentes</h2>
      <div v-if="!store.pendingTransfers.length" class="rounded-2xl border border-dashed border-slate-300 p-8 text-center">
        <CheckCircle :size="32" class="mx-auto mb-3 text-emerald-600" />
        <p class="font-semibold text-slate-700">Tudo acertado!</p>
        <p class="mt-1 text-xs text-slate-500">Nenhum pagamento pendente.</p>
      </div>
      <article v-for="transfer in store.pendingTransfers" :key="`${transfer.fromMemberId}-${transfer.toMemberId}`" class="space-y-3 rounded-2xl bg-white p-4 shadow-sm">
        <div class="flex items-center gap-2 text-sm">
          <span class="font-semibold">{{ getMemberName(transfer.fromMemberId) }}</span>
          <ArrowRight :size="16" class="text-slate-400" />
          <span class="font-semibold">{{ getMemberName(transfer.toMemberId) }}</span>
          <span class="ml-auto font-bold">{{ formatCurrency(transfer.amount) }}</span>
        </div>
        <button type="button" :disabled="!finance.canWrite" class="w-full rounded-xl bg-emerald-50 p-3 text-sm font-semibold text-emerald-700 disabled:opacity-50" @click="openPayment(transfer)">Registrar pagamento</button>
      </article>
    </section>
    <form v-if="selectedTransfer" class="space-y-4 rounded-2xl border border-slate-200 bg-white p-4" @submit.prevent="confirmPayment">
      <div class="flex items-center justify-between">
        <h2 class="font-semibold">Confirmar pagamento</h2>
        <button type="button" aria-label="Fechar formulário" :disabled="finance.busy" @click="closePayment"><X :size="20" /></button>
      </div>
      <p class="text-sm text-slate-500">{{ getMemberName(selectedTransfer.fromMemberId) }} pagou para {{ getMemberName(selectedTransfer.toMemberId) }}.</p>
      <p v-if="currentPending" class="text-sm text-slate-600">Saldo desta transferência: {{ formatCurrency(currentPending.amount) }}</p>
      <p v-else class="text-sm text-amber-700">Esta transferência não está mais pendente. Confira os saldos atualizados.</p>
      <label class="block text-sm font-medium">
        Valor efetivamente pago (R$)
        <input v-model="amount" inputmode="decimal" :disabled="finance.busy" class="mt-1 w-full rounded-xl border border-slate-200 p-3" />
      </label>
      <p class="text-xs text-slate-500">Registre somente pagamentos já realizados.</p>
      <p v-if="error" role="alert" class="text-sm text-red-600">{{ error }}</p>
      <button type="submit" :disabled="!finance.canWrite || !currentPending" class="w-full rounded-xl bg-emerald-700 p-3 font-semibold text-white disabled:opacity-50">{{ finance.busy ? 'Aguarde...' : 'Confirmar pagamento' }}</button>
    </form>
    <section class="space-y-3">
      <h2 class="font-semibold text-slate-800">Histórico de pagamentos</h2>
      <p v-if="!store.settlements.length" class="text-sm text-slate-500">Nenhum pagamento registrado.</p>
      <article v-for="settlement in store.settlements" :key="settlement.id" class="flex items-center gap-3 rounded-2xl bg-white p-4 shadow-sm">
        <div class="rounded-xl bg-emerald-50 p-3"><Wallet :size="20" class="text-emerald-700" /></div>
        <div class="min-w-0 flex-1">
          <p class="text-sm font-semibold">{{ getMemberName(settlement.fromMemberId) }} → {{ getMemberName(settlement.toMemberId) }}</p>
          <p class="mt-1 text-xs text-slate-500">{{ new Date(settlement.createdAt).toLocaleDateString('pt-BR') }}</p>
          <p v-if="settlement.reversedAt" class="mt-1 text-xs font-medium text-slate-500">Estornado em {{ new Date(settlement.reversedAt).toLocaleDateString('pt-BR') }} por {{ getMemberName(settlement.reversedById ?? 0) }}</p>
        </div>
        <div class="text-right">
          <p class="text-sm font-bold" :class="settlement.reversedAt ? 'text-slate-400 line-through' : 'text-emerald-700'">{{ formatCurrency(settlement.amount) }}</p>
          <button v-if="canReverse(settlement)" type="button" :disabled="!finance.canWrite" class="mt-2 inline-flex items-center gap-1 rounded-lg p-2 text-xs font-medium text-red-600 disabled:opacity-50" @click="reversePayment(settlement)"><Undo2 :size="15" /> Estornar</button>
        </div>
      </article>
    </section>
  </div>
</template>
