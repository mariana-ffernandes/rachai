<script setup lang="ts">
import { RouterView } from 'vue-router'

import AppHeader from '@/components/AppHeader.vue'
import BottomNavigation from '@/components/BottomNavigation.vue'
</script>

<template>
    <div class="min-h-dvh bg-slate-100">
        <div class="mx-auto min-h-dvh max-w-lg bg-slate-50">
            <AppHeader />

            <main class="px-5 pt-5 pb-32">
                <RouterView />
            </main>

            <BottomNavigation />
        </div>
    </div>
</template>
