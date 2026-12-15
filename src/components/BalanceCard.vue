<script setup lang="ts">
import { formatCurrency } from '@/utils/currency'

defineProps<{
    label: string
    amount: number
    variant?: 'default' | 'danger' | 'success'
}>()
</script>

<template>
    <div class="rounded-2xl border border-slate-100 bg-white p-4 shadow-sm">
        <slot name="icon" />

        <p class="mt-3 text-xs font-medium text-slate-500">
            {{ label }}
        </p>

        <p class="mt-1 text-xl font-bold tracking-tight" :class="{
            'text-slate-800': !variant || variant === 'default',
            'text-red-600': variant === 'danger',
            'text-emerald-600': variant === 'success',
        }">
            {{ formatCurrency(amount) }}
        </p>
    </div>
</template>
