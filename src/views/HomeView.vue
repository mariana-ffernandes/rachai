<script setup lang="ts">
import {
    Wallet,
    ChartPie,
    ArrowUpRight,
    ArrowDownLeft,
    Plus,
    ShoppingCart,
    Fuel,
    CalendarDays,
} from '@lucide/vue'


import { RouterLink } from 'vue-router'

import BalanceCard from '@/components/BalanceCard.vue'
import { mockTrip } from '@/mocks/trip'
import { formatCurrency } from '@/utils/currency'
import { usePurchasesStore } from '@/stores/purchases'
import { computed } from 'vue'
import { useExpensesStore } from '@/stores/expenses'
import { splitAmount } from '@/utils/split'
import { useSettlementsStore } from '@/stores/settlements'
import { useAuthStore } from '@/stores/auth'

const settlementsStore = useSettlementsStore()
const expensesStore = useExpensesStore()
const auth = useAuthStore()
const currentUserId = auth.requireMember().id

const balance = computed(() =>
    settlementsStore.getMemberBalance(currentUserId),
)

const amountToPay = computed(() =>
    Math.max(0, -balance.value),
)

const amountToReceive = computed(() =>
    Math.max(0, balance.value),
)

const recentExpenses = computed(() =>
    expensesStore.expenses.slice(0, 3),
)

function getMemberName(id: number): string {
    return trip.members.find(member => member.id === id)?.name
        ?? 'Integrante'
}
const trip = mockTrip
const purchasesStore = usePurchasesStore()
</script>

<template>
    <div class="space-y-6">
        <!-- Saudação -->
        <section>
            <h1 class="text-2xl font-bold tracking-tight text-slate-900">
                Olá, {{ auth.member?.display_name }}! 👋
            </h1>

            <p class="mt-1 text-sm text-slate-500">
                Vamos organizar nossa próxima viagem?
            </p>
        </section>

        <!-- Informações da viagem -->
        <section class="rounded-3xl bg-gradient-to-br from-emerald-700 to-emerald-900 p-5 text-white shadow-sm">
            <p class="text-xs font-medium text-emerald-200">
                NOSSA PRÓXIMA VIAGEM
            </p>

            <h2 class="mt-2 text-2xl font-bold">
                {{ trip.name }} 🌴
            </h2>

            <div class="mt-3 flex items-center gap-2 text-sm text-emerald-100">
                <CalendarDays :size="16" />
                <span>30 dez — 05 jan</span>
            </div>

            <div class="my-5 border-t border-white/20"></div>

            <p class="mb-3 text-xs text-emerald-200">
                Integrantes da viagem
            </p>

            <div class="flex justify-between gap-2">
                <div v-for="member in trip.members" :key="member.id" class="flex flex-1 flex-col items-center gap-2">
                    <div class="flex h-10 w-10 items-center justify-center rounded-full text-xs font-bold"
                        :class="member.color">
                        {{ member.initials }}
                    </div>

                    <span class="text-xs text-emerald-100">
                        {{ member.name }}
                    </span>
                </div>
            </div>
        </section>

        <!-- Resumo financeiro -->
        <section>
            <h2 class="mb-3 font-semibold text-slate-800">
                Resumo financeiro
            </h2>

            <div class="grid grid-cols-2 gap-3">
                <BalanceCard label="Total previsto" :amount="purchasesStore.totalPlanned">
                    <template #icon>
                        <ChartPie :size="21" class="text-emerald-600" />
                    </template>
                </BalanceCard>

                <BalanceCard label="Total gasto" :amount="expensesStore.totalSpent">
                    <template #icon>
                        <Wallet :size="21" class="text-emerald-600" />
                    </template>
                </BalanceCard>

                <BalanceCard label="Você deve" :amount="amountToPay" variant="danger">
                    <template #icon>
                        <ArrowUpRight :size="21" class="text-red-500" />
                    </template>
                </BalanceCard>

                <BalanceCard label="A receber" :amount="amountToReceive" variant="success">
                    <template #icon>
                        <ArrowDownLeft :size="21" class="text-emerald-600" />
                    </template>
                </BalanceCard>
            </div>
        </section>

        <!-- Ações rápidas -->
        <section class="grid grid-cols-2 gap-3">
            <RouterLink :to="{ name: 'expenses' }"
                class="flex flex-col items-center gap-2 rounded-2xl bg-emerald-700 p-4 text-white transition hover:bg-emerald-800">
                <Plus :size="23" />

                <span class="text-sm font-semibold">
                    Nova despesa
                </span>
            </RouterLink>

            <RouterLink :to="{ name: 'purchases' }"
                class="flex flex-col items-center gap-2 rounded-2xl bg-emerald-100 p-4 text-emerald-800 transition hover:bg-emerald-200">
                <ShoppingCart :size="23" />

                <span class="text-sm font-semibold">
                    Planejar compra
                </span>
            </RouterLink>
        </section>

        <!-- Últimas despesas -->
        <section>
            <div class="mb-3 flex items-center justify-between">
                <h2 class="font-semibold text-slate-800">
                    Últimas despesas
                </h2>

                <RouterLink :to="{ name: 'expenses' }" class="text-xs font-medium text-emerald-700">
                    Ver todas
                </RouterLink>
            </div>

            <div v-if="!recentExpenses.length"
                class="rounded-2xl border border-dashed border-slate-300 p-6 text-center text-sm text-slate-500">
                Nenhuma despesa registrada.
            </div>

            <div v-for="expense in recentExpenses" :key="expense.id"
                class="flex items-center gap-3 rounded-2xl border border-slate-100 bg-white p-4 shadow-sm">
                <div class="rounded-xl bg-emerald-50 p-3">
                    <Fuel :size="21" class="text-emerald-700" />
                </div>

                <div class="min-w-0 flex-1">
                    <p class="truncate text-sm font-semibold text-slate-800">
                        {{ expense.description }}
                    </p>

                    <p class="mt-1 text-xs text-slate-500">
                        Pago por {{ getMemberName(expense.paidById) }}
                    </p>
                </div>

                <div class="text-right">
                    <p class="text-sm font-bold text-slate-800">
                        {{ formatCurrency(expense.amount) }}
                    </p>

                    <p class="mt-1 text-xs text-slate-500">
                        Sua parte:
                        {{
                            formatCurrency(
                                splitAmount(
                                    expense.amount,
                                    expense.participantIds,
                                )[currentUserId] ?? 0,
                            )
                        }}
                    </p>
                </div>
            </div>
        </section>
    </div>
</template>
