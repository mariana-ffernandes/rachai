<script setup lang="ts">
import { computed, ref } from 'vue'
import { LogOut, Shield, Users } from '@lucide/vue'
import { useAuthStore } from '@/stores/auth'

const auth = useAuthStore()
const error = ref('')
const loading = ref(false)

const initials = computed(() =>
    auth.member?.display_name.slice(0, 2).toUpperCase() ?? '',
)

async function handleLogout() {
    loading.value = true
    error.value = ''

    try {
        await auth.logout()
    } catch (err) {
        error.value = err instanceof Error
            ? err.message
            : 'Não foi possível sair.'
    } finally {
        loading.value = false
    }
}
</script>

<template>
    <div class="space-y-5">
        <section>
            <h1 class="text-2xl font-bold text-slate-900">
                Meu perfil
            </h1>

            <p class="mt-1 text-sm text-slate-500">
                Informações da sua conta.
            </p>
        </section>

        <section class="rounded-3xl bg-white p-6 text-center shadow-sm">
            <div
                class="mx-auto flex h-20 w-20 items-center justify-center rounded-full bg-emerald-100 text-2xl font-bold text-emerald-800">
                {{ initials }}
            </div>

            <h2 class="mt-4 text-xl font-bold text-slate-900">
                {{ auth.member?.display_name }}
            </h2>

            <p class="mt-1 text-sm text-slate-500">
                {{ auth.isAdmin ? 'Administradora' : 'Integrante' }}
            </p>
        </section>

        <section class="space-y-4 rounded-2xl bg-white p-4 shadow-sm">
            <div class="flex items-center gap-3">
                <Users :size="22" class="text-emerald-600" />

                <div>
                    <p class="text-sm font-semibold">Meu grupo</p>
                    <p class="text-xs text-slate-500">
                        Réveillon em Ubatuba
                    </p>
                </div>
            </div>

            <div class="border-t border-slate-100"></div>

            <div class="flex items-center gap-3">
                <Shield :size="22" class="text-emerald-600" />

                <div>
                    <p class="text-sm font-semibold">Tipo de acesso</p>
                    <p class="text-xs text-slate-500">
                        {{ auth.isAdmin ? 'Administrador' : 'Membro' }}
                    </p>
                </div>
            </div>
        </section>

        <p v-if="error" role="alert" class="text-sm text-red-600">
            {{ error }}
        </p>

        <button type="button" :disabled="loading"
            class="flex w-full items-center justify-center gap-2 rounded-xl bg-red-50 p-4 font-semibold text-red-600"
            @click="handleLogout">
            <LogOut :size="20" />
            {{ loading ? 'Saindo...' : 'Sair da conta' }}
        </button>
    </div>
</template>
