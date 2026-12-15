<script setup lang="ts">
import { onMounted, onUnmounted, ref } from 'vue'
import { RouterView } from 'vue-router'
import AppHeader from '@/components/AppHeader.vue'
import BottomNavigation from '@/components/BottomNavigation.vue'
import { useFinanceStore } from '@/stores/finance'
import { useAuthStore } from '@/stores/auth'
import { supabase } from '@/services/supabase'

const finance = useFinanceStore()
const auth = useAuthStore()
const logoutError = ref('')
let unsubscribeAuth: (() => void) | undefined

async function exitAccount() {
  try {
    await auth.logout()
  } catch (err) {
    logoutError.value = err instanceof Error ? err.message : 'Não foi possível sair da conta.'
  }
}
let interval: ReturnType<typeof setInterval> | undefined

function refreshVisible() {
  if (document.visibilityState === 'visible') void finance.refresh()
}

onMounted(() => {
  void finance.refresh()
  const { data } = supabase.auth.onAuthStateChange((event, session) => {
    if (event === 'SIGNED_OUT' || (session && session.user.id !== auth.member?.user_id)) {
      // A identidade mudou em outra aba. Descarte as stores antigas.
      window.location.replace(import.meta.env.BASE_URL)
    }
  })
  unsubscribeAuth = () => data.subscription.unsubscribe()
  interval = setInterval(refreshVisible, 15000)
  window.addEventListener('focus', refreshVisible)
  window.addEventListener('online', refreshVisible)
  document.addEventListener('visibilitychange', refreshVisible)
})

onUnmounted(() => {
  unsubscribeAuth?.()
  if (interval !== undefined) clearInterval(interval)
  window.removeEventListener('focus', refreshVisible)
  window.removeEventListener('online', refreshVisible)
  document.removeEventListener('visibilitychange', refreshVisible)
})
</script>

<template>
  <div class="min-h-dvh bg-slate-100">
    <div class="mx-auto min-h-dvh max-w-lg bg-slate-50">
      <AppHeader />
      <main class="px-5 pt-5 pb-32">
        <div v-if="finance.error" role="alert" class="mb-4 rounded-xl bg-amber-50 p-4 text-sm text-amber-900">
          <p class="font-semibold">Não foi possível atualizar os dados.</p>
          <p class="mt-1">{{ finance.error }}</p>
          <p class="mt-1">Os dados exibidos podem estar desatualizados. Novas operações ficam bloqueadas até atualizar.
          </p>
          <button type="button" :disabled="finance.loading || finance.busy"
            class="mt-3 rounded-lg bg-amber-100 px-3 py-2 font-semibold disabled:opacity-50" @click="finance.refresh()">
            Tentar novamente
          </button>
          <button v-if="!finance.ready" type="button" class="ml-2 px-3 py-2 underline" @click="exitAccount">
            Sair da conta
          </button>
          <p v-if="logoutError" class="mt-1 text-red-700">{{ logoutError }}</p>
        </div>
        <div v-if="!finance.ready && !finance.error" role="status" class="py-10 text-center text-sm text-slate-500">
          Carregando dados do grupo…
        </div>
        <div v-if="finance.notice && finance.ready" role="status"
          class="mb-4 flex items-center justify-between gap-3 rounded-xl bg-emerald-50 p-3 text-sm text-emerald-800">
          <span>{{ finance.notice }}</span>
          <button type="button" class="p-2 underline" @click="finance.clearNotice()">Fechar</button>
        </div>
        <RouterView v-if="finance.ready" />
      </main>
      <BottomNavigation />
    </div>
  </div>
</template>
