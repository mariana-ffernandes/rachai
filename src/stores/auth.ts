import { ref, computed } from 'vue'
import { defineStore } from 'pinia'
import { supabase } from '@/services/supabase'

interface GroupMember {
  id: number
  group_id: string
  user_id: string
  display_name: string
  role: 'admin' | 'member'
}

export const useAuthStore = defineStore('auth', () => {
  const member = ref<GroupMember | null>(null)

  const isAuthenticated = computed(() => member.value !== null)

  const isAdmin = computed(() => member.value?.role === 'admin')

  async function loadMember(userId: string) {
    const { data, error } = await supabase
      .from('group_members')
      .select('id, group_id, user_id, display_name, role')
      .eq('user_id', userId)
      .single()

    if (error || !data) {
      throw new Error('Não foi possível localizar seu grupo.')
    }

    member.value = data as GroupMember
  }

  async function restoreSession() {
    const { data, error } = await supabase.auth.getSession()

    if (error || !data.session) {
      member.value = null
      return
    }

    const userId = data.session.user.id

    if (member.value?.user_id === userId) return

    member.value = null

    await loadMember(userId)
  }

  async function login(email: string, password: string) {
    const { data, error } = await supabase.auth.signInWithPassword({
      email: email.trim().toLowerCase(),
      password,
    })

    if (error || !data.user) {
      throw new Error('E-mail ou senha inválidos.')
    }

    try {
      await loadMember(data.user.id)
    } catch (err) {
      await supabase.auth.signOut({ scope: 'local' })
      member.value = null
      throw err
    }
  }

  async function logout() {
    const { error } = await supabase.auth.signOut({
      scope: 'local',
    })

    if (error) {
      throw new Error('Não foi possível sair da conta.')
    }

    member.value = null

    // Limpa também os dados temporários das stores financeiras.
    window.location.replace(import.meta.env.BASE_URL)
  }

  function requireMember(): GroupMember {
    if (!member.value) {
      throw new Error('Usuário não autenticado.')
    }

    return member.value
  }

  return {
    member,
    isAuthenticated,
    isAdmin,
    login,
    logout,
    restoreSession,
    requireMember,
  }
})
