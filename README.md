# ProfitLens

Plataforma de gestão de lucratividade para empreendedores digitais brasileiros. Mostra receita,
taxas, comissões, reembolsos e despesas — e o lucro líquido real de cada produto digital.

## Stack

- **Frontend:** React 19 + TypeScript + Vite (SPA), CSS próprio (responsivo)
- **Backend:** Supabase (PostgreSQL + Auth + Row Level Security)
- **Cálculos:** valores monetários em centavos (inteiros), precisão exata de 2 casas

## Rodando localmente

```bash
npm install
cp .env.example .env   # preencha com as credenciais públicas do Supabase
npm run dev            # http://localhost:3000
```

Variáveis necessárias (somente chave **pública**, nunca a service_role):

```
VITE_SUPABASE_URL=https://SEU-PROJETO.supabase.co
VITE_SUPABASE_ANON_KEY=sb_publishable_...
```

## Scripts

| Comando | Descrição |
| --- | --- |
| `npm run dev` | Servidor de desenvolvimento na porta 3000 |
| `npm run build` | Typecheck + build de produção em `dist/` |
| `npm run preview` | Pré-visualização do build |
| `npm test` | Testes unitários dos cálculos financeiros |

## Banco de dados

O schema aplicado está versionado em [`supabase/migrations/0001_profitlens_core.sql`](supabase/migrations/0001_profitlens_core.sql).

Tabelas: `products`, `sales`, `expenses`.

- `user_id` referencia `auth.users` e é **forçado por trigger** a partir de `auth.uid()`.
- RLS habilitado e **forçado** em todas as tabelas, com políticas de select/insert/update/delete
  restritas ao dono do registro.
- `anon` não tem acesso às tabelas.
- `sales.client_token` e `expenses.client_token` têm índice único por usuário, impedindo
  lançamentos duplicados por reenvio de formulário.
- CHECK constraints validam categorias, quantidades e valores não negativos.

## Autenticação

Supabase Auth com e-mail e senha: cadastro, login, logout, recuperação de senha
(`/recuperar-senha` → link por e-mail → `/redefinir-senha`).

Páginas privadas são bloqueadas por rota protegida (`RequireAuth`) e, principalmente, por RLS no
banco — a interface não é o mecanismo de segurança.

## Estrutura

```
src/
  components/     UI (shell, modais, gráficos, campos)
  context/        Auth, dados (Supabase) e notificações
  lib/            dinheiro, datas, cálculos financeiros, validação, CSV
  pages/          login, cadastro, senha, dashboard, produtos, vendas, despesas, relatórios
supabase/
  migrations/     schema SQL aplicado no projeto
```
