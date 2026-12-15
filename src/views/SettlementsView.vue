<script setup lang="ts">
import { computed, ref } from 'vue'
import {
    ArrowRight,
    CheckCircle,
    Wallet,
    X,
} from '@lucide/vue'

import { mockTrip } from '@/mocks/trip'
import { useSettlementsStore } from '@/stores/settlements'
import { formatCurrency } from '@/utils/currency'

import type { Transfer } from '@/types/settlement'

import { useAuthStore } from '@/stores/auth'

const store = useSettlementsStore()
const members = mockTrip.members
const auth = useAuthStore()
const currentUserId = auth.requireMember().id

const selectedTransfer = ref<Transfer | null>(null)
const amount = ref('')
const error = ref('')

const myBalance = computed(() =>
    store.getMemberBalance(currentUserId),
)

function getMemberName(id: number): string {
    return members.find(member => member.id === id)?.name
        ?? 'Integrante'
}

function openPayment(transfer: Transfer) {
    selectedTransfer.value = { ...transfer }

    amount.value = (transfer.amount / 100)
        .toFixed(2)
        .replace('.', ',')

    error.value = ''
}

function closePayment() {
    selectedTransfer.value = null
    amount.value = ''
    error.value = ''
}

function confirmPayment() {
    const transfer = selectedTransfer.value

    if (!transfer) return

    if (!/^\d{1,9}([,.]\d{1,2})?$/.test(amount.value.trim())) {
        error.value = 'Informe um valor válido.'
        return
    }

    const cents = Math.round(
        Number(amount.value.replace(',', '.')) * 100,
    )

    try {
        store.addSettlement({
            ...transfer,
            amount: cents,
        })

        closePayment()
    } catch (err) {
        error.value = err instanceof Error
            ? err.message
            : 'Não foi possível registrar o pagamento.'
    }
}
</script>

<template>
    <div class="space-y-5">
        <section>
            <h1 class="text-2xl font-bold text-slate-900">
                Acerto de contas
            </h1>

            <p class="mt-1 text-sm text-slate-500">
                Organize os pagamentos do grupo.
            </p>
        </section>

        <!-- Resumo individual -->
        <section class="rounded-3xl bg-emerald-800 p-5 text-white">
            <p class="text-sm text-emerald-200">
                Seu saldo pendente
            </p>

            <p class="mt-1 text-3xl font-bold">
                {{ formatCurrency(Math.abs(myBalance)) }}
            </p>

            <p class="mt-2 text-sm text-emerald-100">
                {{
                    myBalance > 0
                        ? 'Você tem valores a receber'
                        : myBalance < 0 ? 'Você tem valores a pagar' : 'Você está em dia!' }} </p>

                    <div class="my-4 border-t border-white/20"></div>

                    <p class="text-xs text-emerald-200">
                        Total pendente do grupo
                    </p>

                    <p class="mt-1 text-xl font-semibold">
                        {{ formatCurrency(store.totalPending) }}
                    </p>
        </section>

        <!-- Saldo dos integrantes -->
        <section class="space-y-3">
            <h2 class="font-semibold text-slate-800">
                Saldo dos integrantes
            </h2>

            <div class="divide-y divide-slate-100 rounded-2xl bg-white p-4 shadow-sm">
                <div v-for="member in members" :key="member.id" class="flex items-center gap-3 py-3">
                    <div class="flex h-10 w-10 items-center justify-center rounded-full text-xs font-bold"
                        :class="member.color">
                        {{ member.initials }}
                    </div>

                    <div class="flex-1">
                        <p class="text-sm font-semibold">
                            {{ member.name }}
                        </p>

                        <p class="text-xs text-slate-500">
                            {{
                                store.getMemberBalance(member.id) > 0
                                    ? 'A receber'
                                    : store.getMemberBalance(member.id) < 0 ? 'A pagar' : 'Quitado' }} </p>
                    </div>

                    <p class="text-sm font-bold" :class="{
                        'text-emerald-600':
                            store.getMemberBalance(member.id) > 0,
                        'text-red-600':
                            store.getMemberBalance(member.id) < 0,
                        'text-slate-400':
                            store.getMemberBalance(member.id) === 0,
                    }">
                        {{ formatCurrency(store.getMemberBalance(member.id)) }}
                    </p>
                </div>
            </div>
        </section>

        <!-- Transferências -->
        <section class="space-y-3">
            <h2 class="font-semibold text-slate-800">
                Transferências pendentes
            </h2>

            <div v-if="!store.pendingTransfers.length"
                class="rounded-2xl border border-dashed border-slate-300 p-8 text-center">
                <CheckCircle :size="32" class="mx-auto mb-3 text-emerald-600" />

                <p class="font-semibold text-slate-700">
                    Tudo acertado!
                </p>

                <p class="mt-1 text-xs text-slate-500">
                    Nenhum pagamento pendente.
                </p>
            </div>

            <article v-for="transfer in store.pendingTransfers" :key="`${transfer.fromMemberId}-${transfer.toMemberId}`"
                class="space-y-3 rounded-2xl bg-white p-4 shadow-sm">
                <div class="flex items-center gap-2 text-sm">
                    <span class="font-semibold">
                        {{ getMemberName(transfer.fromMemberId) }}
                    </span>

                    <ArrowRight :size="16" class="text-slate-400" />

                    <span class="font-semibold">
                        {{ getMemberName(transfer.toMemberId) }}
                    </span>

                    <span class="ml-auto font-bold">
                        {{ formatCurrency(transfer.amount) }}
                    </span>
                </div>

                <button type="button" class="w-full rounded-xl bg-emerald-50 p-3 text-sm font-semibold text-emerald-700"
                    @click="openPayment(transfer)">
                    Registrar pagamento
                </button>
            </article>
        </section>

        <!-- Formulário de pagamento -->
        <form v-if="selectedTransfer" class="space-y-4 rounded-2xl border border-slate-200 bg-white p-4"
            @submit.prevent="confirmPayment">
            <div class="flex items-center justify-between">
                <h2 class="font-semibold">
                    Confirmar pagamento
                </h2>

                <button type="button" aria-label="Fechar formulário" @click="closePayment">
                    <X :size="20" />
                </button>
            </div>

            <p class="text-sm text-slate-500">
                {{ getMemberName(selectedTransfer.fromMemberId) }}
                pagou para
                {{ getMemberName(selectedTransfer.toMemberId) }}.
            </p>

            <label class="block text-sm font-medium">
                Valor efetivamente pago (R$)

                <input v-model="amount" inputmode="decimal"
                    class="mt-1 w-full rounded-xl border border-slate-200 p-3" />
            </label>

            <p class="text-xs text-slate-500">
                Registre somente pagamentos já realizados.
            </p>

            <p v-if="error" role="alert" class="text-sm text-red-600">
                {{ error }}
            </p>

            <button type="submit" class="w-full rounded-xl bg-emerald-700 p-3 font-semibold text-white">
                Confirmar pagamento
            </button>
        </form>

        <!-- Histórico -->
        <section class="space-y-3">
            <h2 class="font-semibold text-slate-800">
                Histórico de pagamentos
            </h2>

            <p v-if="!store.settlements.length" class="text-sm text-slate-500">
                Nenhum pagamento registrado.
            </p>

            <article v-for="settlement in store.settlements" :key="settlement.id"
                class="flex items-center gap-3 rounded-2xl bg-white p-4 shadow-sm">
                <div class="rounded-xl bg-emerald-50 p-3">
                    <Wallet :size="20" class="text-emerald-700" />
                </div>

                <div class="min-w-0 flex-1">
                    <p class="text-sm font-semibold">
                        {{ getMemberName(settlement.fromMemberId) }}
                        →
                        {{ getMemberName(settlement.toMemberId) }}
                    </p>

                    <p class="mt-1 text-xs text-slate-500">
                        {{
                            new Date(settlement.createdAt)
                                .toLocaleDateString('pt-BR')
                        }}
                    </p>
                </div>

                <p class="text-sm font-bold text-emerald-700">
                    {{ formatCurrency(settlement.amount) }}
                </p>
            </article>
        </section>
    </div>
</template>
