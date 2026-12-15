<script setup lang="ts">
import {
    House,
    ShoppingBag,
    Receipt,
    Wallet,
    UserRound,
} from '@lucide/vue'

import { RouterLink, useRoute } from 'vue-router'

const route = useRoute()

const navigation = [
    {
        name: 'home',
        label: 'Início',
        icon: House,
    },
    {
        name: 'purchases',
        label: 'Compras',
        icon: ShoppingBag,
    },
    {
        name: 'expenses',
        label: 'Despesas',
        icon: Receipt,
    },
    {
        name: 'settlements',
        label: 'Acertos',
        icon: Wallet,
    },
    {
        name: 'profile',
        label: 'Perfil',
        icon: UserRound,
    },
]
</script>

<template>
    <nav aria-label="Navegação principal"
        class="fixed inset-x-0 bottom-0 z-30 mx-auto flex max-w-lg justify-around border-t border-slate-200 bg-white px-2 pt-3 pb-[calc(0.75rem+env(safe-area-inset-bottom))]">
        <RouterLink v-for="item in navigation" :key="item.name" :to="{ name: item.name }"
            class="flex flex-1 flex-col items-center gap-1" :class="route.name === item.name
                    ? 'font-semibold text-emerald-700'
                    : 'text-slate-400'
                ">
            <component :is="item.icon" :size="22" />

            <span class="text-[11px]">
                {{ item.label }}
            </span>
        </RouterLink>
    </nav>
</template>
