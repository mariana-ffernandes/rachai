<script setup lang="ts">
import { computed, ref } from 'vue'
import { LogOut, Shield, Users, Lock } from '@lucide/vue'
import { useAuthStore } from '@/stores/auth'
import { useFinanceStore } from '@/stores/finance'
import { supabase } from '@/services/supabase'

const auth = useAuthStore()
const finance = useFinanceStore()
const error = ref('')
const loading = ref(false)
const passwordOpen = ref(false)
const currentPassword = ref('')
const newPassword = ref('')
const confirmPassword = ref('')
const changingPassword = ref(false)
const passwordError = ref('')
const passwordSuccess = ref('')

function closePassword() {
  passwordOpen.value = false
  currentPassword.value = ''
  newPassword.value = ''
  confirmPassword.value = ''
  passwordError.value = ''
}

async function changePassword() {
  if (changingPassword.value || finance.busy) return
  passwordError.value = ''
  passwordSuccess.value = ''
  if (newPassword.value.length < 12 || newPassword.value !== confirmPassword.value || !currentPassword.value || newPassword.value === currentPassword.value) {
    passwordError.value = 'Informe a senha atual e uma nova senha diferente, com pelo menos 12 caracteres. Confirme a nova senha.'
    return
  }
  changingPassword.value = true
  try {
    const { error } = await supabase.auth.updateUser({ password: newPassword.value, current_password: currentPassword.value })
    if (error) throw new Error(error.message)
    closePassword()
    passwordSuccess.value = 'Senha alterada. Use a nova senha no próximo login.'
  } catch (err) {
    passwordError.value = err instanceof Error ? err.message : 'Não foi possível alterar a senha.'
  } finally {
    changingPassword.value = false
  }
}
const initials = computed(() => auth.member?.display_name.slice(0, 2).toUpperCase() ?? '')

async function handleLogout() {
  if (loading.value || finance.busy || changingPassword.value) return
  loading.value = true
  error.value = ''
  try {
    await auth.logout()
  } catch (err) {
    error.value = err instanceof Error ? err.message : 'Não foi possível sair.'
  } finally {
    loading.value = false
  }
}
</script>

<template>
  <div class="space-y-5">
    <section>
      <h1 class="text-2xl font-bold text-slate-900">Meu perfil</h1>
      <p class="mt-1 text-sm text-slate-500">Informações da sua conta.</p>
    </section>
    <section class="rounded-3xl bg-white p-6 text-center shadow-sm">
      <div class="mx-auto flex h-20 w-20 items-center justify-center rounded-full bg-emerald-100 text-2xl font-bold text-emerald-800">{{ initials }}</div>
      <h2 class="mt-4 text-xl font-bold text-slate-900">{{ auth.member?.display_name }}</h2>
      <p class="mt-1 text-sm text-slate-500">{{ auth.isAdmin ? 'Administradora' : 'Integrante' }}</p>
    </section>
    <section class="space-y-4 rounded-2xl bg-white p-4 shadow-sm">
      <div class="flex items-center gap-3">
        <Users :size="22" class="text-emerald-600" />
        <div>
          <p class="text-sm font-semibold">Meu grupo</p>
          <p class="text-xs text-slate-500">{{ finance.requireTrip().name }}</p>
        </div>
      </div>
      <div class="border-t border-slate-100"></div>
      <div class="flex items-center gap-3">
        <Shield :size="22" class="text-emerald-600" />
        <div>
          <p class="text-sm font-semibold">Tipo de acesso</p>
          <p class="text-xs text-slate-500">{{ auth.isAdmin ? 'Administrador' : 'Membro' }}</p>
        </div>
      </div>
    </section>
    <section class="space-y-3 rounded-2xl bg-white p-4 shadow-sm">
      <button v-if="!passwordOpen" type="button" class="flex w-full items-center gap-3 text-sm font-semibold text-slate-800" @click="passwordOpen = true; passwordSuccess = ''"><Lock :size="20" class="text-emerald-700" /> Alterar senha</button>
      <form v-else class="space-y-3" @submit.prevent="changePassword">
        <h2 class="font-semibold">Alterar senha</h2>
        <label class="block text-sm font-medium">Senha atual<input v-model="currentPassword" type="password" autocomplete="current-password" required :disabled="changingPassword" class="mt-1 w-full rounded-xl border border-slate-200 p-3" /></label>
        <label class="block text-sm font-medium">Nova senha<input v-model="newPassword" type="password" autocomplete="new-password" minlength="12" required :disabled="changingPassword" class="mt-1 w-full rounded-xl border border-slate-200 p-3" /></label>
        <label class="block text-sm font-medium">Confirme a nova senha<input v-model="confirmPassword" type="password" autocomplete="new-password" minlength="12" required :disabled="changingPassword" class="mt-1 w-full rounded-xl border border-slate-200 p-3" /></label>
        <p v-if="passwordError" role="alert" class="text-sm text-red-600">{{ passwordError }}</p>
        <button type="submit" :disabled="changingPassword || finance.busy" class="w-full rounded-xl bg-emerald-700 p-3 text-sm font-semibold text-white disabled:opacity-50">{{ changingPassword ? 'Alterando...' : 'Salvar nova senha' }}</button>
        <button type="button" :disabled="changingPassword" class="w-full p-2 text-sm text-slate-500" @click="closePassword">Cancelar</button>
      </form>
      <p v-if="passwordSuccess" role="status" class="text-sm text-emerald-700">{{ passwordSuccess }}</p>
    </section>
    <p v-if="error" role="alert" class="text-sm text-red-600">{{ error }}</p>
    <button type="button" :disabled="loading || finance.busy || changingPassword" class="flex w-full items-center justify-center gap-2 rounded-xl bg-red-50 p-4 font-semibold text-red-600 disabled:opacity-50" @click="handleLogout">
      <LogOut :size="20" />
      {{ loading ? 'Saindo...' : 'Sair da conta' }}
    </button>
  </div>
</template>
