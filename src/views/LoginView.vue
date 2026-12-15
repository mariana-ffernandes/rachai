<script setup lang="ts">
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { Wallet, Mail, Lock, Eye, EyeOff } from '@lucide/vue'
import { useAuthStore } from '@/stores/auth'

const auth = useAuthStore()
const router = useRouter()

const email = ref('')
const password = ref('')
const showPassword = ref(false)
const loading = ref(false)
const error = ref('')

async function handleLogin() {
    if (loading.value) return

    error.value = ''
    loading.value = true

    try {
        await auth.login(email.value, password.value)

        await router.replace({ name: 'home' })
    } catch (err) {
        error.value = err instanceof Error
            ? err.message
            : 'Não foi possível entrar.'
    } finally {
        loading.value = false
    }
}
</script>

<template>
    <main class="flex min-h-dvh items-center justify-center bg-slate-100 p-6">
        <div class="w-full max-w-sm rounded-3xl bg-white p-7 shadow-sm">
            <!-- Identidade visual -->
            <div class="mb-8 text-center">
                <div class="mx-auto mb-4 flex h-20 w-20 items-center justify-center rounded-3xl bg-emerald-100">
                    <Wallet :size="40" class="text-emerald-700" />
                </div>

                <h1 class="text-4xl font-bold text-emerald-800">
                    rachaí.
                </h1>

                <p class="mt-2 text-sm text-slate-500">
                    Divida gastos, multiplique momentos.
                </p>
            </div>

            <h2 class="text-xl font-bold text-slate-900">
                Bem-vindo de volta!
            </h2>

            <p class="mt-1 text-sm text-slate-500">
                Entre para acessar seu grupo.
            </p>

            <form class="mt-6 space-y-4" @submit.prevent="handleLogin">
                <!-- E-mail -->
                <label class="block text-sm font-medium text-slate-700">
                    E-mail

                    <div class="mt-1 flex items-center gap-3 rounded-xl border border-slate-200 p-3">
                        <Mail :size="19" class="text-slate-400" />

                        <input v-model="email" type="email" autocomplete="email" placeholder="Seu e-mail" required
                            class="min-w-0 flex-1 outline-none" />
                    </div>
                </label>

                <!-- Senha -->
                <label class="block text-sm font-medium text-slate-700">
                    Senha

                    <div class="mt-1 flex items-center gap-3 rounded-xl border border-slate-200 p-3">
                        <Lock :size="19" class="text-slate-400" />

                        <input v-model="password" :type="showPassword ? 'text' : 'password'"
                            autocomplete="current-password" placeholder="Sua senha" required
                            class="min-w-0 flex-1 outline-none" />

                        <button type="button" :aria-label="showPassword ? 'Ocultar senha' : 'Mostrar senha'"
                            class="text-slate-400" @click="showPassword = !showPassword">
                            <EyeOff v-if="showPassword" :size="19" />
                            <Eye v-else :size="19" />
                        </button>
                    </div>
                </label>

                <p v-if="error" role="alert" class="rounded-xl bg-red-50 p-3 text-sm text-red-600">
                    {{ error }}
                </p>

                <button type="submit" :disabled="loading"
                    class="w-full rounded-xl bg-emerald-700 p-4 font-semibold text-white disabled:opacity-50">
                    {{ loading ? 'Entrando...' : 'Entrar' }}
                </button>
            </form>

            <p class="mt-6 text-center text-xs text-slate-400">
                Acesso exclusivo aos integrantes do grupo.
            </p>
        </div>
    </main>
</template>
