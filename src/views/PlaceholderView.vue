<script setup lang="ts">
import { Construction } from '@lucide/vue'

defineProps<{
    title: string
}>()
</script>

<template>
    <section>
        <h1 class="text-2xl font-bold text-slate-900">
            {{ title }}
        </h1>

        <div class="mt-6 flex flex-col items-center rounded-3xl border border-slate-100 bg-white p-10 text-center">
            <div class="mb-4 rounded-2xl bg-emerald-50 p-4">
                <Construction :size="32" class="text-emerald-700" />
            </div>

            <h2 class="font-semibold text-slate-800">
                Em desenvolvimento
            </h2>

            <p class="mt-2 text-sm text-slate-500">
                Em breve, você poderá utilizar esta funcionalidade.
            </p>
        </div>
    </section>
</template>
