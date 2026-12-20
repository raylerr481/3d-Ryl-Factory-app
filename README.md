# 3D-Ryl Factory

Aplicação web responsiva (celular e computador) para administrar produtos, catálogo, vendas e clientes da 3D-Ryl.

## Recursos
- Painel com resumo de vendas, pedidos, produtos, clientes e estoque.
- Cadastro, edição e exclusão de produtos com preço, custo e estoque.
- Catálogo de produtos.
- Registro de vendas, baixa automática do estoque e estado pago/pendente.
- Cadastro de clientes.
- Exportação de backup JSON.
- Interface em espanhol e português.
- PWA básico com suporte offline após primeira abertura.

## Como usar
Abra `index.html` no navegador ou publique o repositório com GitHub Pages (Settings → Pages → Deploy from a branch → main → /(root)). A aplicação funciona sem compilação ou instalação.

## Importante sobre privacidade e dados
Esta primeira versão salva os dados no armazenamento local do navegador. Não existe ainda autenticação real, banco de dados remoto nem sincronização entre dispositivos/usuários. Não use dados confidenciais nem prometa acesso privado a clientes até integrar backend, autenticação e permissões.

## Download
No GitHub: Code → Download ZIP.

## Gerar instaladores para Windows e Android
1. Abra a aba **Actions** deste repositório no GitHub.
2. Selecione **Build 3D-Ryl Factory installers**.
3. Clique em **Run workflow** e confirme em **Run workflow**.
4. Quando os dois trabalhos terminarem, abra a execução e baixe os artefatos:
   - `3D-Ryl-Factory-Windows-EXE`: instalador portátil `.exe`.
   - `3D-Ryl-Factory-Android-APK`: APK de teste para Android.

O APK gerado pelo fluxo é uma versão **debug**, adequada para instalação de teste; não é um APK de publicação assinado para Google Play. A versão Windows é portátil. Os arquivos só aparecem para download depois que a execução do GitHub Actions terminar com sucesso.

A geração dos instaladores não adiciona autenticação, banco de dados remoto ou sincronização. Os dados continuam locais em cada aparelho.

## Sincronización en la nube (preparada, pendiente de conexión)
La arquitectura recomendada usa un proyecto Supabase dedicado a 3D-Ryl Factory, separado de Bitey/BiteFixes. El esquema inicial está en `supabase/migrations/001_initial.sql` y el endurecimiento de permisos/RPC en `supabase/migrations/002_security_hardening.sql`; aplica ambas migraciones en ese orden. La guía de configuración está en `supabase/SETUP.md`.

**Importante:** esto prepara la base de datos y las reglas de seguridad, pero la sincronización todavía no está activa en la interfaz. Para activarla hay que crear el proyecto Supabase, ejecutar la migración, registrar al administrador y conectar el cliente de la app con la URL y la clave pública del proyecto. Nunca añadir una clave `service_role` al código cliente.
