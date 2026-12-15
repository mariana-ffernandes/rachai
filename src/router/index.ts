import { createRouter, createWebHistory } from 'vue-router'

import DefaultLayout from '@/layouts/DefaultLayout.vue'

import HomeView from '@/views/HomeView.vue'
import PurchasesView from '@/views/PurchasesView.vue'
import ExpensesView from '@/views/ExpensesView.vue'
import SettlementsView from '@/views/SettlementsView.vue'
import LoginView from '@/views/LoginView.vue'
import ProfileView from '@/views/ProfileView.vue'

import { useAuthStore } from '@/stores/auth'

const router = createRouter({
  history: createWebHistory(import.meta.env.BASE_URL),

  scrollBehavior() {
    return { top: 0 }
  },

  routes: [
    {
      path: '/login',
      name: 'login',
      component: LoginView,
    },
    {
      path: '/',
      component: DefaultLayout,
      meta: { requiresAuth: true },

      children: [
        {
          path: '',
          name: 'home',
          component: HomeView,
        },
        {
          path: 'compras',
          name: 'purchases',
          component: PurchasesView,
        },
        {
          path: 'despesas',
          name: 'expenses',
          component: ExpensesView,
        },
        {
          path: 'acertos',
          name: 'settlements',
          component: SettlementsView,
        },
        {
          path: 'perfil',
          name: 'profile',
          component: ProfileView,
        },
      ],
    },
    {
      path: '/:pathMatch(.*)*',
      redirect: '/',
    },
  ],
})

router.beforeEach(async (to) => {
  const auth = useAuthStore()

  try {
    await auth.restoreSession()
  } catch {
    if (to.name !== 'login') {
      return { name: 'login' }
    }

    return true
  }

  if (to.meta.requiresAuth && !auth.isAuthenticated) {
    return { name: 'login' }
  }

  if (to.name === 'login' && auth.isAuthenticated) {
    return { name: 'home' }
  }

  return true
})

export default router
