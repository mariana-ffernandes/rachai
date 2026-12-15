import { createRouter, createWebHistory } from 'vue-router'

import DefaultLayout from '@/layouts/DefaultLayout.vue'
import HomeView from '@/views/HomeView.vue'
import PlaceholderView from '@/views/PlaceholderView.vue'
import PurchasesView from '@/views/PurchasesView.vue'
import ExpensesView from '@/views/ExpensesView.vue'
import SettlementsView from '@/views/SettlementsView.vue'

const router = createRouter({
  history: createWebHistory(import.meta.env.BASE_URL),
  routes: [
    {
      path: '/',
      component: DefaultLayout,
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
          component: PlaceholderView,
          props: { title: 'Meu perfil' },
        },
      ],
    },
    {
      path: '/:pathMatch(.*)*',
      redirect: '/',
    },
  ],
})

export default router
