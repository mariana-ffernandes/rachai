<script setup lang="ts">
import { Wallet } from '@lucide/vue'
import { RouterLink } from 'vue-router'

import { computed } from 'vue'
import { useAuthStore } from '@/stores/auth'

const auth = useAuthStore()

const initials = computed(() =>
    auth.member?.display_name.slice(0, 2).toUpperCase() ?? '',
)
</script>

<template>
    <header class="sticky top-0 z-20 flex items-center justify-between border-b border-slate-100 bg-white px-5 py-4">
        <RouterLink :to="{ name: 'home' }" class="flex items-center gap-2">
            <div class="rounded-xl bg-emerald-100 p-2">
                <Wallet :size="22" class="text-emerald-700" />
            </div>

            <span class="text-2xl font-bold tracking-tight text-emerald-800">
                rachaí.
            </span>
        </RouterLink>

        <RouterLink :to="{ name: 'profile' }" aria-label="Meu perfil"
            class="flex h-10 w-10 items-center justify-center rounded-full bg-emerald-100 text-sm font-semibold text-emerald-800">
            {{ initials }}
        </RouterLink>
    </header>
</template>
