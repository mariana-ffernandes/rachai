# Rachaí — integração financeira com Supabase

## Pré-requisitos

As três migrations anteriores devem estar aplicadas no projeto remoto; a store `auth.ts`, o serviço `supabase.ts`, os tipos de compras/despesas/acertos e os utilitários `split.ts`, `settlements.ts`, `currency.ts` devem estar conforme as etapas anteriores. Faça um commit ou stash antes de substituir arquivos. Este pacote não contém credenciais.

## 1. Migration de leitura

No terminal do projeto:

```bash
npx supabase migration list --remote
npx supabase migration new create_financial_snapshot
```

Cole **todo** o conteúdo de `sql/get_financial_snapshot.sql` no arquivo SQL novo (com timestamp gerado pelo CLI, na pasta `supabase/migrations`). Não copie a pasta `sql` para o projeto. A função é SECURITY INVOKER, utiliza as políticas de SELECT existentes e carrega o grupo, integrantes, compras, despesas, rateios e acertos em uma única leitura.

```bash
npx supabase db push --remote --dry-run
npx supabase db push --remote
npx supabase migration list --remote
```

Confirme que só a migration nova será aplicada; se a migration financeira anterior ainda estiver pendente, aplique-a na ordem correta primeiro. Não execute também pelo SQL Editor.

## 2. Arquivos para copiar

- Novo: `src/stores/finance.ts`
- Substituir: `src/stores/purchases.ts`, `src/stores/expenses.ts`, `src/stores/settlements.ts`, `src/layouts/DefaultLayout.vue`.

Preserve `auth.ts`, `supabase.ts`, os tipos, os utilitários, os componentes e as rotas. Se você personalizou o layout, incorpore as mudanças em vez de sobrescrevê-lo. O layout espera a leitura inicial antes de montar as telas e atualiza a cada 15 segundos quando visível, ao retornar para a aba e ao reconectar. Se a leitura falhar, mostra aviso e bloqueia novas gravações até atualizar. O logout continua descartando o estado em memória.

## 3. Ajustes nas views (não pule esta etapa)

Os trechos abaixo são alterações pontuais sobre os arquivos desenvolvidos na conversa, não substituições completas. O código atual de todas as views não está disponível neste pacote.

### PurchasesView.vue

Acrescente o import e instancie a store:

```ts
import { useFinanceStore } from '@/stores/finance'
const finance = useFinanceStore()
```

Remova o import de `mockTrip` e substitua `const members = mockTrip.members` por:

```ts
const members = computed(() => finance.members)
```

No script (não no template), substitua `members.map(...)` por `members.value.map(...)` na inicialização dos participantes e em `resetForm()`; se houver `members.find`, faça o mesmo. Mantenha `currentUserId` obtido pelo `auth.requireMember().id`. No template, `members` continua sem `.value`.

Substitua `savePurchase` por:

```ts
async function savePurchase() {
  error.value = ''
  if (!description.value.trim()) {
    error.value = 'Informe a descrição da compra.'
    return
  }
  if (amountInCents.value <= 0) {
    error.value = 'Informe um valor válido.'
    return
  }
  if (!participantIds.value.length) {
    error.value = 'Selecione pelo menos um participante.'
    return
  }
  if (!finance.canWrite) return
  try {
    await store.addPurchase({
      description: description.value,
      category: category.value,
      estimatedAmount: amountInCents.value,
      participantIds: [...participantIds.value],
    })
    resetForm()
    showForm.value = false
  } catch (err) {
    error.value = err instanceof Error ? err.message : 'Não foi possível salvar a compra.'
  }
}
```

Crie o handler de exclusão:

```ts
async function removePurchase(id: string) {
  if (!finance.canWrite || !window.confirm('Excluir esta compra planejada?')) return
  try {
    await store.removePurchase(id)
  } catch (err) {
    window.alert(err instanceof Error ? err.message : 'Não foi possível excluir a compra.')
  }
}
```

No botão de excluir, troque `@click="store.removePurchase(purchase.id)"` por `@click="removePurchase(purchase.id)"`. Acrescente `:disabled="!finance.canWrite"` e `disabled:opacity-50` à classe desse botão e do botão `type="submit"`. No botão de salvar pode trocar o texto por `{{ finance.busy ? 'Salvando...' : 'Adicionar compra' }}`. Mantenha `getLinkedExpense`, os indicadores e a rota de conversão já existentes.

### ExpensesView.vue

Importe e instancie `useFinanceStore` como na view de compras. Remova o import de `mockTrip`, troque `members` por `computed(() => finance.members)` e ajuste `members.map` / `members.find` para `members.value.map` / `members.value.find` dentro do script. Mantenha os imports `computed`, `ref`, `watch` e a lógica de conversão por `plannedPurchaseId`.

Na função existente, troque `function saveExpense()` por `async function saveExpense()` e acrescente `if (!finance.canWrite) return` imediatamente antes do `try`. Troque `store.addExpense({ ... })` por `await store.addExpense({ ... })`, preservando **todos** os argumentos, inclusive o vínculo `plannedPurchaseId`. Mantenha `closeForm()` somente após o await e o `catch` existente.

Crie o handler:

```ts
async function removeExpense(id: string) {
  if (
    !finance.canWrite ||
    !window.confirm('Excluir esta despesa? Isso recalcula os saldos do grupo.')
  )
    return
  try {
    await store.removeExpense(id)
  } catch (err) {
    window.alert(err instanceof Error ? err.message : 'Não foi possível excluir a despesa.')
  }
}
```

Troque `@click="store.removeExpense(expense.id)"` por `@click="removeExpense(expense.id)"` no botão de exclusão. Acrescente `:disabled="!finance.canWrite"` e a classe `disabled:opacity-50` aos botões de excluir e salvar. No formulário, a prévia continua usando `splitAmount`, mas no histórico, substitua apenas a expressão que recalcula a parte individual por:

```vue
{{ formatCurrency(expense.shares[currentUserId] ?? 0) }}
```

Mantenha a função `resetForm()` limpando `plannedPurchaseId`, e `closeForm()` limpando o query param, como já foi corrigido.

### SettlementsView.vue

Importe e instancie `useFinanceStore`, remova `mockTrip`, use `const members = computed(() => finance.members)` e altere `members.find` para `members.value.find` no script. Mantenha o usuário atual vindo de `auth`.

Troque `function confirmPayment()` por `async function confirmPayment()` e coloque `if (!finance.canWrite) return` antes do `try`. Troque `store.addSettlement({ ... })` por `await store.addSettlement({ ... })`. Mantenha `closePayment()` após o await. Adicione `:disabled="!finance.canWrite"` e a classe `disabled:opacity-50` aos botões Registrar pagamento e Confirmar pagamento.

### HomeView.vue

Importe e instancie `useFinanceStore`, remova o import de `mockTrip` e substitua:

```ts
const trip = mockTrip
```

por:

```ts
const trip = computed(() => finance.requireTrip())
```

Na função `getMemberName`, use `trip.value.members.find(...)`. No template, `trip.name` e `trip.members` continuam iguais. Remova o import `splitAmount` se não estiver sendo utilizado em outro ponto. Na parte individual das últimas despesas, use a informação gravada pelo PostgreSQL:

```vue
{{ formatCurrency(expense.shares[currentUserId] ?? 0) }}
```

Mantenha `purchasesStore.totalPlanned`, `expensesStore.totalSpent` e o saldo vindo da store de acertos. Se o template ainda utiliza datas fixas, substitua `30 dez — 05 jan` por `{{ formatTripDate(trip.startDate) }} — {{ formatTripDate(trip.endDate) }}` e adicione no script:

```ts
function formatTripDate(date: string | null) {
  if (!date) return 'A definir'
  return new Intl.DateTimeFormat('pt-BR', {
    day: '2-digit',
    month: 'short',
    timeZone: 'UTC',
  }).format(new Date(`${date}T12:00:00Z`))
}
```

### ProfileView.vue

Importe e instancie `useFinanceStore`; substitua o nome fixo do grupo no template por `{{ finance.requireTrip().name }}`. O layout já espera os dados antes de montar a view. Não altere o logout.

## 4. Testes

```bash
npm run type-check
npm run build
npm run dev
```

Use valores de teste, não dados reais: cadastre uma compra planejada de R$ 180,00 para quatro pessoas, atualize a página, confirme por R$ 160,00 paga por Gabriel, confira o saldo de R$ 40,00 da Marifer e o crédito de R$ 120,00 de Gabriel. Registre R$ 20,00 de Marifer para Gabriel: gasto total continua R$ 160,00 e saldo devedor dela passa a R$ 20,00. Abra uma sessão em janela anônima de outro integrante e confira a atualização automática (em até aproximadamente 15 segundos com a aba ativa e conexão funcionando). Teste exclusão de uma despesa vinculada separadamente, **antes de fazer acertos**: a compra deve voltar a pendente. Teste falha de conexão e reconsulta antes de repetir uma gravação.

Para verificar dados administrativos pelo SQL Editor:

```sql
SELECT * FROM public.planned_purchases;
SELECT * FROM public.expenses;
SELECT * FROM public.expense_splits;
SELECT * FROM public.settlements;
```

A visão administrativa não é um teste de RLS. Precisamos também testar acesso sem autenticação, usuário sem participação no grupo e chamadas RPC cruzadas. Os testes de concorrência no banco e o comportamento de sessão em múltiplos dispositivos ainda precisam ser realizados.

## Limitações

- O app carrega o grupo inteiro (adequado aos quatro integrantes; não é uma solução paginada para grandes grupos).
- A sincronização usa polling, não WebSocket/Realtime. Não funciona offline e não há fila de gravações.
- Não há idempotência de despesas avulsas, compras novas ou pagamentos parciais quando uma requisição falha de forma ambígua. Confira o histórico antes de tentar novamente. O bloqueio no frontend evita chamadas locais simultâneas, mas não resolve reenvios após falhas de rede.
- Todos os membros podem registrar e excluir os dados permitidos pelas RPCs existentes. Não há auditoria nem confirmação bancária; pagamentos são registros manuais. Excluir despesas após acertos altera saldos; edição e estorno continuam pendentes.
- Cada conta ainda pertence a um único grupo na store de autenticação existente. A troca de grupo não foi implementada.
- Os arquivos foram preparados com base nas interfaces anteriores; não foram compilados dentro do seu projeto nem executados no banco remoto.

Após validar, confira `git status`, mantenha `.env.local` ignorado e faça o commit:

```bash
git add .
git commit -m "feat: persist shared finances in Supabase"
git push -u origin HEAD
```
