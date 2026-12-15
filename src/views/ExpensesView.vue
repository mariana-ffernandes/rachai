<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { usePurchasesStore } from '@/stores/purchases'
import { Plus, Receipt, Trash2, X } from '@lucide/vue'


import { useExpensesStore } from '@/stores/expenses'
import { formatCurrency } from '@/utils/currency'
import { splitAmount } from '@/utils/split'

import type { PurchaseCategory } from '@/types/purchase'
import { useAuthStore } from '@/stores/auth'
import { useFinanceStore } from '@/stores/finance'

const route = useRoute()
const router = useRouter()
const purchasesStore = usePurchasesStore()

const plannedPurchaseId = ref<string | null>(null)

const finance = useFinanceStore()
const store = useExpensesStore()
const members = computed(() => finance.members)
const auth = useAuthStore()
const currentUserId = auth.requireMember().id
const showForm = ref(false)
const description = ref('')
const category = ref<PurchaseCategory>('Transporte')
const amount = ref('')
const paidById = ref(currentUserId)
const error = ref('')

const participantIds = ref<number[]>(
    members.value.map(member => member.id),
)

const categories: PurchaseCategory[] = [
    'Bebidas',
    'Narguilé',
    'Mercado',
    'Transporte',
    'Hospedagem',
    'Outros',
]

const amountInCents = computed(() => {
    const value = amount.value.trim()

    if (!/^\d{1,9}([,.]\d{1,2})?$/.test(value)) {
        return 0
    }

    return Math.round(Number(value.replace(',', '.')) * 100)
})

const shares = computed<Record<number, number>>(() => {
    if (!participantIds.value.length) return {}

    return splitAmount(
        amountInCents.value,
        participantIds.value,
    )
})

function getMemberName(id: number): string {
    return members.value.find(member => member.id === id)?.name
        ?? 'Integrante'
}

function resetForm() {
    description.value = ''
    category.value = 'Transporte'
    amount.value = ''
    paidById.value = currentUserId
    participantIds.value = members.value.map(member => member.id)
    error.value = ''
    plannedPurchaseId.value = null
}

function openForm() {
    if (!finance.canWrite) return
    resetForm()
    showForm.value = true
}

async function saveExpense() {
    if (!finance.canWrite) return
    error.value = ''

    if (!description.value.trim()) {
        error.value = 'Informe a descrição.'
        return
    }

    if (amountInCents.value <= 0) {
        error.value = 'Informe um valor válido.'
        return
    }

    if (!participantIds.value.length) {
        error.value = 'Selecione pelo menos um participante.'
        return
    }
    try {
        await store.addExpense({
            description: description.value,
            category: category.value,
            amount: amountInCents.value,
            paidById: paidById.value,
            participantIds: [...participantIds.value],

            ...(plannedPurchaseId.value
                ? { plannedPurchaseId: plannedPurchaseId.value }
                : {}),
        })

        closeForm()
    } catch (err) {
        error.value = err instanceof Error
            ? err.message
            : 'Não foi possível salvar a despesa.'
    }
}

async function removeExpense(id: string) {
    if (!finance.canWrite || !window.confirm('Excluir esta despesa? Isso recalcula os saldos do grupo.')) return
    try {
        await store.removeExpense(id)
    } catch (err) {
        window.alert(err instanceof Error ? err.message : 'Não foi possível excluir a despesa.')
    }
}

function closeForm() {
    resetForm()
    showForm.value = false

    if (route.query.purchaseId) {
        void router.replace({ name: 'expenses' })
    }
}

watch(
    () => route.query.purchaseId,
    (purchaseId) => {
        if (typeof purchaseId !== 'string') {
            if (plannedPurchaseId.value !== null) {
                resetForm()
                showForm.value = false
            }

            return
        }

        const purchase = purchasesStore.purchases.find(
            item => item.id === purchaseId,
        )

        const alreadyPurchased = store.expenses.some(
            expense => expense.plannedPurchaseId === purchaseId,
        )

        if (!purchase || alreadyPurchased) {
            closeForm()
            return
        }

        resetForm()

        plannedPurchaseId.value = purchase.id
        description.value = purchase.description
        category.value = purchase.category

        amount.value = (purchase.estimatedAmount / 100)
            .toFixed(2)
            .replace('.', ',')

        participantIds.value = [...purchase.participantIds]

        showForm.value = true
    },
    { immediate: true },
)


</script>

<template>
    <div class="space-y-5">
        <section>
            <h1 class="text-2xl font-bold text-slate-900">
                Despesas
            </h1>

            <p class="mt-1 text-sm text-slate-500">
                Acompanhe os gastos realizados.
            </p>
        </section>

        <!-- Resumo -->
        <section class="rounded-3xl bg-emerald-800 p-5 text-white">
            <p class="text-sm text-emerald-200">
                Total gasto
            </p>

            <p class="mt-1 text-3xl font-bold">
                {{ formatCurrency(store.totalSpent) }}
            </p>

            <div class="my-4 border-t border-white/20"></div>

            <div class="grid grid-cols-2 gap-3">
                <div>
                    <p class="text-xs text-emerald-200">
                        Você pagou
                    </p>
                    <p class="mt-1 text-lg font-semibold">
                        {{ formatCurrency(store.getMemberPaid(currentUserId)) }}
                    </p>
                </div>

                <div>
                    <p class="text-xs text-emerald-200">
                        Sua parte
                    </p>
                    <p class="mt-1 text-lg font-semibold">
                        {{ formatCurrency(store.getMemberShare(currentUserId)) }}
                    </p>
                </div>
            </div>
        </section>

        <button v-if="!showForm" type="button"
            class="flex w-full items-center justify-center gap-2 rounded-xl bg-emerald-700 p-4 font-semibold text-white disabled:opacity-50"
            :disabled="!finance.canWrite" @click="openForm">
            <Plus :size="20" />
            Nova despesa
        </button>

        <!-- Formulário -->
        <form v-if="showForm" class="space-y-4 rounded-2xl border border-slate-200 bg-white p-4"
            @submit.prevent="saveExpense">
            <div class="flex items-center justify-between">

                <h2 class="font-semibold">
                    {{
                        plannedPurchaseId
                            ? 'Confirmar compra'
                            : 'Nova despesa'
                    }}
                </h2>


                <button type="button" aria-label="Fechar formulário" class="p-2 text-slate-400" :disabled="finance.busy" @click="closeForm">
                    <X :size="20" />
                </button>
            </div>


            <div v-if="plannedPurchaseId" class="rounded-xl bg-emerald-50 p-3 text-sm text-emerald-800">
                Esta despesa está vinculada a uma compra planejada.
                Confira o valor real e informe quem efetuou o pagamento.
            </div>


            <label class="block text-sm font-medium">
                Descrição

                <input v-model="description" :disabled="finance.busy" placeholder="Ex.: Abastecimento"
                    class="mt-1 w-full rounded-xl border border-slate-200 p-3" />
            </label>

            <label class="block text-sm font-medium">
                Categoria

                <select v-model="category" :disabled="finance.busy" class="mt-1 w-full rounded-xl border border-slate-200 bg-white p-3">
                    <option v-for="item in categories" :key="item" :value="item">
                        {{ item }}
                    </option>
                </select>
            </label>

            <label class="block text-sm font-medium">
                Valor pago (R$)

                <input v-model="amount" :disabled="finance.busy" inputmode="decimal" placeholder="0,00"
                    class="mt-1 w-full rounded-xl border border-slate-200 p-3" />
            </label>

            <label class="block text-sm font-medium">
                Quem pagou?

                <select v-model="paidById" :disabled="finance.busy" class="mt-1 w-full rounded-xl border border-slate-200 bg-white p-3">
                    <option v-for="member in members" :key="member.id" :value="member.id">
                        {{ member.name }}
                    </option>
                </select>
            </label>

            <div>
                <p class="mb-2 text-sm font-semibold">
                    Quem participa do rateio?
                </p>

                <label v-for="member in members" :key="member.id"
                    class="flex items-center gap-3 border-b border-slate-100 py-3">
                    <input v-model="participantIds" :disabled="finance.busy" type="checkbox" :value="member.id"
                        class="h-5 w-5 accent-emerald-700" />

                    <span class="flex h-8 w-8 items-center justify-center rounded-full text-xs font-semibold"
                        :class="member.color">
                        {{ member.initials }}
                    </span>

                    <span class="flex-1 text-sm">
                        {{ member.name }}
                    </span>

                    <span class="text-sm font-medium">
                        {{ formatCurrency(shares[member.id] ?? 0) }}
                    </span>
                </label>
            </div>

            <div v-if="participantIds.length" class="rounded-xl bg-emerald-50 p-4">
                <p class="text-xs text-emerald-700">
                    {{ getMemberName(paidById) }} terá a receber
                    nesta despesa
                </p>

                <p class="mt-1 text-xl font-bold text-emerald-800">
                    {{
                        formatCurrency(
                            amountInCents - (shares[paidById] ?? 0),
                        )
                    }}
                </p>
            </div>

            <p v-if="error" role="alert" class="text-sm text-red-600">
                {{ error }}
            </p>

            <button type="submit" class="w-full rounded-xl bg-emerald-700 p-3 font-semibold text-white disabled:opacity-50" :disabled="!finance.canWrite">
                {{ finance.busy ? 'Aguarde...' : 'Salvar despesa' }}
            </button>
        </form>

        <!-- Histórico -->
        <section class="space-y-3">
            <h2 class="font-semibold text-slate-800">
                Histórico de despesas
            </h2>

            <div v-if="!store.expenses.length"
                class="rounded-2xl border border-dashed border-slate-300 p-8 text-center">
                <Receipt :size="32" class="mx-auto mb-3 text-slate-400" />

                <p class="text-sm font-medium text-slate-600">
                    Nenhuma despesa registrada
                </p>
            </div>

            <article v-for="expense in store.expenses" :key="expense.id"
                class="rounded-2xl border border-slate-100 bg-white p-4 shadow-sm">
                <div class="flex items-center gap-3">
                    <div class="rounded-xl bg-emerald-50 p-3">
                        <Receipt :size="20" class="text-emerald-700" />
                    </div>

                    <div class="min-w-0 flex-1">
                        <p class="break-words text-sm font-semibold">
                            {{ expense.description }}
                        </p>

                        <p class="mt-1 text-xs text-slate-500">
                            Pago por {{ getMemberName(expense.paidById) }}
                        </p>

                        <p class="text-xs text-slate-400">
                            {{ expense.category }}
                        </p>
                    </div>

                    <p class="text-sm font-bold">
                        {{ formatCurrency(expense.amount) }}
                    </p>
                </div>

                <div class="mt-3 flex items-center justify-between border-t border-slate-100 pt-3">
                    <span class="text-xs text-slate-500">
                        Sua parte:
                        {{ formatCurrency(expense.shares[currentUserId] ?? 0) }}
                    </span>

                    <button type="button" aria-label="Excluir despesa" class="rounded-lg p-2 text-red-500 disabled:opacity-50" :disabled="!finance.canWrite"
                        @click="removeExpense(expense.id)">
                        <Trash2 :size="17" />
                    </button>
                </div>
            </article>
        </section>
    </div>
</template>
