# O Rei do Octagon

Aplicação React + Vite com autenticação, banco de dados e storage no Supabase.

## Requisitos

- Node.js 20+
- Um projeto Supabase ativo

## Configuração local

1. Instale as dependências:
   `npm install`
2. Crie ou edite o arquivo `.env.local` com os dados do seu projeto Supabase:
   `VITE_SUPABASE_URL`
   `VITE_SUPABASE_ANON_KEY`
   `VITE_ADMIN_EMAIL`
   `APP_URL=http://localhost:3000`
3. No painel do Supabase, abra o SQL Editor e execute o arquivo [`supabase_schema.sql`](./supabase_schema.sql).
4. Crie um bucket público chamado `img` no Supabase Storage.
5. Se quiser manter o visual completo da interface, envie pelo menos:
   `bg.png`
   `logo.png`
6. Rode o projeto:
   `npm run dev`

## Scripts

- `npm run dev`: inicia o servidor local na porta `3000`
- `npm run lint`: valida o TypeScript
- `npm run build`: gera a build de produção
- `npm run clean`: remove a pasta `dist` no Windows

## Observações

- Sem as variáveis do Supabase, a aplicação abre em modo de configuração pendente.
- O sistema usa autenticação do Supabase e tabelas como `profiles`, `invites`, `events`, `fighters`, `fights`, `predictions`, `teams` e `challenges`.
- O e-mail definido em `VITE_ADMIN_EMAIL` recebe criação automática de perfil admin ao entrar pela primeira vez, se ainda não existir em `profiles`.
