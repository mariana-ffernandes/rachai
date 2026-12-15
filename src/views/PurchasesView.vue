<script setup lang="ts">
import { computed, ref } from 'vue'
import { Plus, ShoppingBag, Trash2, X, Pencil } from '@lucide/vue'
import { useFinanceStore } from '@/stores/finance'
import type { StoredPurchase } from '@/stores/finance'
import { usePurchasesStore } from '@/stores/purchases'
import { formatCurrency } from '@/utils/currency'
import { splitAmount } from '@/utils/split'

import type { PurchaseCategory } from '@/types/purchase'
import { RouterLink } from 'vue-router'
import { useExpensesStore } from '@/stores/expenses'

import { useAuthStore } from '@/stores/auth'

const finance = useFinanceStore()
const expensesStore = useExpensesStore()
const store = usePurchasesStore()
const members = computed(() => finance.members)
const auth = useAuthStore()
const currentUserId = auth.requireMember().id

const showForm = ref(false)
const editing = ref<{ id: string; revision: number } | null>(null)
const description = ref('')
const category = ref<PurchaseCategory>('Bebidas')
const amount = ref('')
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
    if (participantIds.value.length === 0) {
        return {}
    }

    return splitAmount(
        amountInCents.value,
        participantIds.value,
    )
})

function resetForm() {
    editing.value = null
    description.value = ''
    category.value = 'Bebidas'
    amount.value = ''
    participantIds.value = members.value.map(member => member.id)
    error.value = ''
}

function openForm() {
    if (!finance.canWrite) return
    resetForm()
    showForm.value = true
}

function openEdit(purchase: StoredPurchase) {
    if (!finance.canWrite || getLinkedExpense(purchase.id)) return
    resetForm()
    editing.value = { id: purchase.id, revision: purchase.revision }
    description.value = purchase.description
    category.value = purchase.category
    amount.value = (purchase.estimatedAmount / 100).toFixed(2).replace('.', ',')
    participantIds.value = [...purchase.participantIds]
    showForm.value = true
    window.scrollTo({ top: 0, behavior: 'smooth' })
}

async function savePurchase() {
    if (!finance.canWrite) return
    error.value = ''
    if (!description.value.trim()) {
        error.value = 'Informe a descrição da compra.'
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
        const purchase = {
            description: description.value,
            category: category.value,
            estimatedAmount: amountInCents.value,
            participantIds: [...participantIds.value],
        }
        if (editing.value) {
            await store.updatePurchase(editing.value.id, editing.value.revision, purchase)
        } else {
            await store.addPurchase(purchase)
        }
        resetForm()
        showForm.value = false
    } catch (err) {
        error.value = err instanceof Error ? err.message : 'Não foi possível salvar a compra.'
    }
}

function getMyShare(
    estimatedAmount: number,
    ids: number[],
) {
    return splitAmount(estimatedAmount, ids)[currentUserId] ?? 0
}

function getLinkedExpense(purchaseId: string) {
    return expensesStore.expenses.find(
        expense => expense.plannedPurchaseId === purchaseId,
    )
}

async function removePurchase(id: string) {
    if (!finance.canWrite || !window.confirm('Excluir esta compra planejada?')) return
    try {
        await store.removePurchase(id)
    } catch (err) {
        window.alert(err instanceof Error ? err.message : 'Não foi possível excluir a compra.')
    }
}

const pendingAmount = computed(() =>
    store.purchases
        .filter(purchase => !getLinkedExpense(purchase.id))
        .reduce(
            (total, purchase) => total + purchase.estimatedAmount,
            0,
        ),
)

const purchasedAmount = computed(() =>
    expensesStore.expenses
        .filter(expense => expense.plannedPurchaseId)
        .reduce(
            (total, expense) => total + expense.amount,
            0,
        ),
)
</script>

<template>
    <div class="space-y-5">
        <section>
            <h1 class="text-2xl font-bold text-slate-900">
                Compras planejadas
            </h1>

            <p class="mt-1 text-sm text-slate-500">
                Organize os gastos antes da viagem.
            </p>
        </section>

        <!-- Resumo -->
        <section class="rounded-3xl bg-emerald-800 p-5 text-white">
            <p class="text-sm text-emerald-200">
                Total planejado
            </p>

            <p class="mt-1 text-3xl font-bold">
                {{ formatCurrency(store.totalPlanned) }}
            </p>

            <div class="my-4 border-t border-white/20"></div>

            <p class="text-xs text-emerald-200">
                Sua parte prevista
            </p>

            <p class="mt-1 text-xl font-semibold">
                {{ formatCurrency(store.getMemberShare(currentUserId)) }}
            </p>


            <div class="my-4 border-t border-white/20"></div>

            <div class="grid grid-cols-2 gap-3">
                <div>
                    <p class="text-xs text-emerald-200">
                        Pendente
                    </p>

                    <p class="mt-1 text-lg font-semibold">
                        {{ formatCurrency(pendingAmount) }}
                    </p>
                </div>

                <div>
                    <p class="text-xs text-emerald-200">
                        Compras realizadas
                    </p>

                    <p class="mt-1 text-lg font-semibold">
                        {{ formatCurrency(purchasedAmount) }}
                    </p>
                </div>
            </div>

        </section>

        <!-- Botão de cadastro -->
        <button v-if="!showForm" type="button"
            class="flex w-full items-center justify-center gap-2 rounded-xl bg-emerald-700 p-4 font-semibold text-white disabled:opacity-50"
            :disabled="!finance.canWrite" @click="openForm">
            <Plus :size="20" />
            Nova compra
        </button>

        <!-- Formulário -->
        <form v-if="showForm" class="space-y-4 rounded-2xl border border-slate-200 bg-white p-4"
            @submit.prevent="savePurchase">
            <div class="flex items-center justify-between">
                <h2 class="font-semibold text-slate-800">
                    {{ editing ? 'Editar compra' : 'Nova compra' }}
                </h2>

                <button type="button" aria-label="Fechar formulário" class="p-2 text-slate-400"
                    :disabled="finance.busy" @click="showForm = false; resetForm()">
                    <X :size="20" />
                </button>
            </div>

            <div>
                <label for="description" class="mb-1 block text-sm font-medium">
                    Descrição
                </label>

                <input id="description" v-model="description" :disabled="finance.busy" placeholder="Ex.: Vodka"
                    class="w-full rounded-xl border border-slate-200 p-3" />
            </div>

            <div>
                <label for="category" class="mb-1 block text-sm font-medium">
                    Categoria
                </label>

                <select id="category" v-model="category" :disabled="finance.busy" class="w-full rounded-xl border border-slate-200 bg-white p-3">
                    <option v-for="item in categories" :key="item" :value="item">
                        {{ item }}
                    </option>
                </select>
            </div>

            <div>
                <label for="amount" class="mb-1 block text-sm font-medium">
                    Valor estimado (R$)
                </label>

                <input id="amount" v-model="amount" :disabled="finance.busy" inputmode="decimal" placeholder="0,00"
                    class="w-full rounded-xl border border-slate-200 p-3" />
            </div>

            <div>
                <p class="mb-3 text-sm font-semibold">
                    Quem vai participar do rateio?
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

            <p v-if="error" role="alert" class="text-sm text-red-600">
                {{ error }}
            </p>

            <button type="submit" class="w-full rounded-xl bg-emerald-700 p-3 font-semibold text-white disabled:opacity-50"
                :disabled="!finance.canWrite">
                {{ finance.busy ? 'Aguarde...' : editing ? 'Salvar alterações' : 'Adicionar compra' }}
            </button>
        </form>

        <!-- Lista -->
        <section class="space-y-3">
            <div class="flex items-center justify-between">
                <h2 class="font-semibold text-slate-800">
                    Lista de compras
                </h2>

                <span class="text-xs text-slate-500">
                    {{ store.purchases.length }} {{ store.purchases.length === 1 ? 'item' : 'itens' }}
                </span>
            </div>

            <div v-if="store.purchases.length === 0"
                class="rounded-2xl border border-dashed border-slate-300 p-8 text-center">
                <ShoppingBag :size="32" class="mx-auto mb-3 text-slate-400" />

                <p class="text-sm font-medium text-slate-600">
                    Nenhuma compra planejada
                </p>

                <p class="mt-1 text-xs text-slate-400">
                    Adicione os itens que vocês pretendem comprar.
                </p>
            </div>

            <article v-for="purchase in store.purchases" :key="purchase.id"
                class="rounded-2xl border border-slate-100 bg-white p-4 shadow-sm">
                <div class="flex items-center gap-3">
                    <div class="rounded-xl bg-emerald-50 p-3">
                        <ShoppingBag :size="20" class="text-emerald-700" />
                    </div>

                    <div class="min-w-0 flex-1">
                        <p class="break-words text-sm font-semibold">
                            {{ purchase.description }}
                        </p>

                        <p class="mt-1 text-xs text-slate-500">
                            {{ purchase.category }} ·
                            {{ purchase.participantIds.length }} pessoas
                        </p>
                    </div>

                    <p class="text-sm font-bold text-slate-800">
                        {{ formatCurrency(purchase.estimatedAmount) }}
                    </p>
                </div>

                <div class="mt-3 flex items-center justify-between border-t border-slate-100 pt-3">
                    <span class="text-xs text-slate-500">
                        Sua parte:
                        {{
                            formatCurrency(
                                getMyShare(
                                    purchase.estimatedAmount,
                                    purchase.participantIds,
                                ),
                            )
                        }}
                    </span>

                    <button v-if="!getLinkedExpense(purchase.id)" type="button" aria-label="Editar compra" :disabled="!finance.canWrite" class="ml-auto rounded-lg p-2 text-emerald-700 disabled:opacity-50" @click="openEdit(purchase)">
                        <Pencil :size="17" />
                    </button>
                    <button type="button" aria-label="Excluir compra" v-if="!getLinkedExpense(purchase.id)"
                        class="rounded-lg p-2 text-red-500 hover:bg-red-50 disabled:opacity-50" @click="removePurchase(purchase.id)"
                        :disabled="!finance.canWrite">
                        <Trash2 :size="17" />
                    </button>
                </div>


                <div class="mt-3 border-t border-slate-100 pt-3">
                    <div v-if="getLinkedExpense(purchase.id)" class="rounded-xl bg-emerald-50 p-3">
                        <p class="text-xs font-semibold text-emerald-700">
                            ✓ Compra realizada
                        </p>

                        <p class="mt-1 text-sm font-medium text-emerald-800">
                            Valor pago:
                            {{
                                formatCurrency(
                                    getLinkedExpense(purchase.id)?.amount ?? 0,
                                )
                            }}
                        </p>
                    </div>

                    <RouterLink v-else-if="finance.canWrite" :to="{
                        name: 'expenses',
                        query: { purchaseId: purchase.id },
                    }" class="block w-full rounded-xl bg-emerald-700 p-3 text-center text-sm font-semibold text-white">
                        Marcar como comprada
                    </RouterLink>
                    <button v-else type="button" disabled class="w-full rounded-xl bg-emerald-700 p-3 text-sm font-semibold text-white opacity-50">
                        Marcar como comprada
                    </button>
                </div>

            </article>
        </section>
    </div>
</template>
