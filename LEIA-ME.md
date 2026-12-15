# Rachaí — publicação PWA

Pacote de arquivos para copiar para a raiz do projeto Vue existente. Nenhuma store, view, migration ou configuração do Supabase é substituída.

## 1. Instalar dependência

No projeto:

```sh
npm install -D vite-plugin-pwa@^1.3.0
```

A versão 1.3.0 introduziu suporte ao Vite 8. Se npm acusar incompatibilidade, não use `--force` ou `--legacy-peer-deps`; confira a versão instalada e o erro.

## 2. Copiar arquivos

Mescle as pastas `public/brand` e `public/icons` com a pasta public existente. Copie `vercel.json` e `index.html` para a raiz. Compare `vite.config.ts` com o atual antes de substituir: o arquivo fornecido conserva os plugins Vue, Vue DevTools, Tailwind e alias @ conhecidos. Se houver outras configurações, mantenha-as e acrescente apenas o import e o bloco VitePWA.

A marca é composta de SVG editável e ícones PNG 192, 512, 512 maskable e 180 (Apple). O plugin gera manifest.webmanifest e sw.js durante a build. Não é necessário criar esses dois arquivos manualmente.

Opcional: para exibir a marca no AppHeader.vue, substitua apenas o conteúdo do RouterLink que contém a carteira e o texto rachaí. (preserve o link e o avatar):

```vue
<img src="/brand/logo.svg" alt="Rachaí" class="h-10 w-auto" />
```

Na LoginView.vue, substitua a caixa do ícone e o h1 visual pelo seguinte h1 (mantenha o slogan e o formulário):

```vue
<h1>
  <img src="/brand/logo.svg" alt="Rachaí" class="mx-auto h-auto w-56 max-w-full" />
</h1>
```

Remova os imports `Wallet` desses componentes apenas se não houver outros usos. O visual dos módulos não precisa mudar.

## 3. Teste local de produção

```sh
npm run type-check
npm run build
npm run preview
```

Abra o endereço exibido pelo Vite Preview (geralmente http://localhost:4173). Em DevTools > Application, confira Manifest, ícones e Service Workers. Teste login, F5 em /despesas, cadastro e logout. O service worker não roda em npm run dev por padrão.

O cache é apenas dos arquivos do app; não há persistência offline dos dados financeiros nem fila offline. Não registre operações sem conexão. O service worker não força recarregamento durante a edição: para ativar uma versão que esteja aguardando, feche todas as abas/janelas do app e reabra.

## 4. Git e Vercel

Confira `git status --short` e `git check-ignore .env.local`. Não versione chaves secretas, senhas, tokens ou `.env.local`. Inclua package-lock.json se usado pelo projeto. Faça o commit e push para main.

Acesse https://vercel.com/new com GitHub, importe o repositório rachai. Framework Vite, root na raiz, build npm run build, output dist, Node 26.x se disponível (igual ao ambiente local), ou 24.x compatível com engines, desde que a build passe. Configure as variáveis de produção VITE_SUPABASE_URL e VITE_SUPABASE_PUBLISHABLE_KEY com os valores de .env.local. Nunca inclua a service_role ou secret key no frontend. Deploy.

O vercel.json permite abrir URLs diretamente com createWebHistory e configura revalidação de sw.js e manifest. A URL final será a fornecida pelo painel; não é possível garantir um subdomínio específico. Se a proteção de deployment impedir os outros integrantes de acessar, ajuste a proteção do deployment de produção; o acesso às informações continua protegido pelo login e RLS, não pelo endereço do site nem pela meta noindex.

No Supabase, em Authentication > URL Configuration, ajuste Site URL para a URL HTTPS definitiva. Se usar fluxos de redirecionamento (recuperação de senha, OAuth etc.), autorize somente os endereços de callback realmente necessários. Mantenha cadastro público e login anônimo desativados. Não afrouxe políticas de banco para corrigir erros de acesso. Não use e-mails inventados de terceiros em fluxos de recuperação.

## 5. Instalação nos celulares

- iPhone: abra a URL em Safari, Compartilhar > Adicionar à Tela de Início > Abrir como App da Web (se aparecer) > Adicionar.
- Android: abra no Chrome, menu ⋮ > Instalar app ou Adicionar à tela inicial > Instalar, conforme a versão.

Teste as contas em dois celulares, recarregue uma rota interna, confira se o ícone e o modo standalone aparecem, sincronize uma despesa de teste, confira os saldos e teste o logout. Remova dados de teste com cuidado; estornar um registro não devolve dinheiro no banco. Não use dados reais até conferir o isolamento de grupos e a autorização das operações em produção.

## Limitações

Arquivos gerados com base nas configurações conhecidas do projeto; a build do Vue e o deploy não foram executados nesta máquina. Não há marca registrada ou verificação de disponibilidade do nome. O aplicativo ainda precisa de internet para as operações financeiras. O pacote não contém segredos.
